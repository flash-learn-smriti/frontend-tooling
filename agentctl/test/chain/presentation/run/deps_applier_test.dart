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
}
