import 'package:agentctl/src/chain/presentation/run/deps_applier.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/data/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/recording_shell.dart';

Step step(String yaml) =>
    Step.parse('docs/specs/t/chains/01-a/01-01-a.md', '---\n$yaml\n---\n');

const _declared =
    'packages: [demo]\n'
    'deps: {add: ["collection:^1.19.0", "dev:fuzz_support"], remove: [equatable]}';

const _host = MapHostEnvironment({'PATH': '/host/bin:/host/sbin'});

void main() {
  late Fixture f;
  late RecordingShell shell;
  late Workspace ws;

  List<String> cmds() => [
    for (final (exe, args) in shell.calls) '$exe ${args.join(' ')}',
  ];

  setUp(() async {
    f = await Fixture.create();
    shell = RecordingShell();
    ws = Workspace(f.dir.path, shell, files: const IoFileStore());
  });
  tearDown(() => f.dispose());

  test("removes, then adds every descriptor in one flutter pub add, in the "
      "package's directory (A1)", () async {
    final r = await DepsApplier(ws, host: _host).apply(step(_declared));
    expect(r.isRight(), isTrue);
    expect(cmds(), [
      'flutter pub remove equatable',
      'flutter pub add collection:^1.19.0 dev:fuzz_support:any',
    ]);
    expect(shell.cwds, [ws.abs('packages/demo'), ws.abs('packages/demo')]);
  });

  test('passes the injected host PATH, SDK first, to pub add', () async {
    final r = await DepsApplier(
      ws,
      host: _host,
      sdk: '/sdk',
    ).apply(step(_declared));
    expect(r.isRight(), isTrue);
    expect(shell.envs.last['PATH'], '/sdk/bin:/host/bin:/host/sbin');
  });

  test(
    'uses dart pub for a package without a Flutter dependency (A2)',
    () async {
      f.write('packages/pure/pubspec.yaml', 'name: pure\nversion: 0.1.0\n');
      final r = await DepsApplier(
        ws,
        host: _host,
      ).apply(step('packages: [pure]\ndeps: {add: ["pub_semver:^2.2.0"]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), ['dart pub add pub_semver:^2.2.0']);
      expect(shell.cwds, [ws.abs('packages/pure')]);
    },
  );

  test('rewrites only the version: line of the pubspec (A3)', () async {
    final before = ws.read('packages/demo/pubspec.yaml');
    final r = await DepsApplier(
      ws,
      host: _host,
    ).apply(step('packages: [demo]\nversion: 0.2.0'));
    expect(r.isRight(), isTrue);
    expect(
      ws.read('packages/demo/pubspec.yaml'),
      before.replaceFirst('version: 0.1.0', 'version: 0.2.0'),
    );
    expect(ws.read('packages/demo/pubspec.yaml'), contains('version: 0.2.0'));
    expect(shell.calls, isEmpty);
  });

  test('runs nothing for a step with neither key (A4)', () async {
    final before = ws.read('packages/demo/pubspec.yaml');
    final r = await DepsApplier(
      ws,
      host: _host,
    ).apply(step('packages: [demo]'));
    expect(r.isRight(), isTrue);
    expect(shell.calls, isEmpty);
    expect(ws.read('packages/demo/pubspec.yaml'), before);
  });

  test("a failing pub add puts the pubspec and pubspec.lock back and returns "
      "pub's last lines (A6)", () async {
    f.write('pubspec.lock', '# lock\npackages: {}\n');
    final pubspec = ws.read('packages/demo/pubspec.yaml');
    final lock = ws.read('pubspec.lock');
    shell
      ..onCall((_, a) => a.contains('remove'), (_) {
        f.write('packages/demo/pubspec.yaml', 'name: demo\n# removed\n');
        f.write('pubspec.lock', '# changed lock\n');
        return const ProcResult(0, '', '');
      })
      ..on(
        (_, a) => a.contains('add'),
        ProcResult(1, [for (var i = 1; i <= 20; i++) 'line $i'].join('\n'), ''),
      );

    final r = await DepsApplier(ws, host: _host).apply(step(_declared));

    final failure = r.getLeft().toNullable();
    expect(failure, isA<GateFailure>());
    expect(failure!.message, contains('line 20'));
    expect(failure.message, contains('line 6'));
    expect(failure.message, isNot(contains('line 5\n')));
    expect(failure.message, isNot(contains('line 1\n')));
    expect((failure as GateFailure).isTransient, isFalse);
    expect(ws.read('packages/demo/pubspec.yaml'), pubspec);
    expect(ws.read('pubspec.lock'), lock);
    expect(shell.calls, hasLength(2));
  });

  test('an outage-looking failure is transient (A6)', () async {
    shell.on(
      (_, a) => a.contains('add'),
      const ProcResult(1, '', 'Could not resolve host: pub.dev'),
    );
    final r = await DepsApplier(ws, host: _host).apply(step(_declared));
    final failure = r.getLeft().toNullable();
    expect(failure, isA<GateFailure>());
    expect((failure! as GateFailure).isTransient, isTrue);
  });

  group('upgrade:', () {
    const a4 =
        'name: demo\nversion: 0.1.0\n'
        'dependencies:\n  equatable: ^2.0.0\n  path: ^1.8.0\n'
        'dev_dependencies:\n  args: ^2.4.0\n';

    test('runs pub remove, then one pub add with the upgrade descriptors '
        'before the add descriptors (A4)', () async {
      f.write('packages/demo/pubspec.yaml', a4);
      final r = await DepsApplier(ws, host: _host).apply(
        step(
          'packages: [demo]\n'
          'deps: {remove: [equatable], add: ["collection:^1.19.0"], '
          'upgrade: ["path:^1.9.0", "args:^2.5.0"]}',
        ),
      );
      expect(r.isRight(), isTrue);
      expect(cmds(), [
        'dart pub remove equatable',
        'dart pub add path:^1.9.0 dev:args:^2.5.0 collection:^1.19.0',
      ]);
      expect(shell.cwds, [ws.abs('packages/demo'), ws.abs('packages/demo')]);
    });

    test('an upgrade of a dev dependency passes the dev: prefix so it '
        'stays one (A4)', () async {
      f.write('packages/demo/pubspec.yaml', a4);
      final r = await DepsApplier(
        ws,
        host: _host,
      ).apply(step('packages: [demo]\ndeps: {upgrade: ["args:^2.5.0"]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), ['dart pub add dev:args:^2.5.0']);
    });

    test('an upgrade-only step runs only pub add (A4)', () async {
      f.write('packages/demo/pubspec.yaml', a4);
      final r = await DepsApplier(
        ws,
        host: _host,
      ).apply(step('packages: [demo]\ndeps: {upgrade: ["path:^1.9.0"]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), ['dart pub add path:^1.9.0']);
    });

    test('a version-solving failure puts the pubspecs back and returns '
        'the conflict report, never transient (A5)', () async {
      const demo =
          'name: demo\nversion: 0.1.0\ndependencies:\n  path: ^1.8.0\n';
      f.write('packages/demo/pubspec.yaml', demo);
      f.write(
        'pubspec.yaml',
        'name: root\nworkspace:\n  - packages/demo\n  - packages/b\n',
      );
      f.write(
        'packages/b/pubspec.yaml',
        'name: b\nversion: 0.1.0\ndependencies:\n  path: ">=1.8.0 <1.9.2"\n',
      );
      f.write('pubspec.lock', '# lock\npackages: {}\n');
      final lock = ws.read('pubspec.lock');
      shell.onCall((_, a) => a.contains('add'), (_) {
        f.write('packages/demo/pubspec.yaml', 'name: demo\n# changed\n');
        f.write('pubspec.lock', '# changed lock\n');
        return const ProcResult(
          65,
          'Resolving dependencies...\n'
              'Because b depends on path >=1.8.0 <1.9.2 and demo depends on '
              'path ^1.9.2, version solving failed.\n'
              'HTTP 503\n',
          '',
        );
      });

      final r = await DepsApplier(
        ws,
        host: _host,
      ).apply(step('packages: [demo]\ndeps: {upgrade: ["path:^1.9.2"]}'));

      final failure = r.getLeft().toNullable();
      expect(failure, isA<GateFailure>());
      expect(
        failure!.message,
        contains('- packages/b/pubspec.yaml: path >=1.8.0 <1.9.2'),
      );
      expect((failure as GateFailure).isTransient, isFalse);
      expect(ws.read('packages/demo/pubspec.yaml'), demo);
      expect(ws.read('pubspec.lock'), lock);
    });
  });
}
