import 'package:agentctl/src/chain/presentation/run/deps_applier.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';
import 'package:test/test.dart';

import '../../../_fixture.dart';
import '../../../support/recording_shell.dart';

Step step(String yaml) =>
    Step.parse('docs/specs/t/chains/01-a/01-01-a.md', '---\n$yaml\n---\n');

const String _kDeclared =
    'packages: [demo]\n'
    'deps: {add: ["collection:^1.19.0", "dev:fuzz_support"], remove: [equatable]}';

const MapHostEnvironment _kHost = MapHostEnvironment(<String, String>{
  'PATH': '/host/bin:/host/sbin',
});

void main() {
  late Fixture f;
  late RecordingShell shell;
  late Workspace ws;

  List<String> cmds() => <String>[
    for (final (String exe, List<dynamic> args) in shell.calls)
      '$exe ${args.join(' ')}',
  ];

  setUp(() async {
    f = await Fixture.create();
    shell = RecordingShell();
    ws = Workspace(f.dir.path, shell, files: const IoFileStore());
  });
  tearDown(() => f.dispose());

  test('removes, then adds every descriptor in one flutter pub add, in the '
      "package's directory (A1)", () async {
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step(_kDeclared));
    expect(r.isRight(), isTrue);
    expect(cmds(), <String>[
      'flutter pub remove equatable',
      'flutter pub add collection:^1.19.0 dev:fuzz_support:any',
    ]);
    expect(shell.cwds, <String>[
      ws.abs('packages/demo'),
      ws.abs('packages/demo'),
    ]);
  });

  test('passes the injected host PATH, SDK first, to pub add', () async {
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
      sdk: '/sdk',
    ).apply(step(_kDeclared));
    expect(r, right<Failure, Unit>(unit));
    expect(shell.envs.last['PATH'], '/sdk/bin:/host/bin:/host/sbin');
  });

  test(
    'uses dart pub for a package without a Flutter dependency (A2)',
    () async {
      f.write('packages/pure/pubspec.yaml', 'name: pure\nversion: 0.1.0\n');
      final Either<Failure, Unit> r = await DepsApplier(
        ws,
        host: _kHost,
      ).apply(step('packages: [pure]\ndeps: {add: ["pub_semver:^2.2.0"]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), <String>['dart pub add pub_semver:^2.2.0']);
      expect(shell.cwds, <String>[ws.abs('packages/pure')]);
    },
  );

  test('rewrites only the version: line of the pubspec (A3)', () async {
    final String before = ws.read('packages/demo/pubspec.yaml');
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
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
    final String before = ws.read('packages/demo/pubspec.yaml');
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step('packages: [demo]'));
    expect(r.isRight(), isTrue);
    expect(shell.calls, isEmpty);
    expect(ws.read('packages/demo/pubspec.yaml'), before);
  });

  test('a failing pub add puts the pubspec and pubspec.lock back and returns '
      "pub's last lines (A6)", () async {
    f.write('pubspec.lock', '# lock\npackages: {}\n');
    final String pubspec = ws.read('packages/demo/pubspec.yaml');
    final String lock = ws.read('pubspec.lock');
    shell
      ..onCall((_, List<String> a) => a.contains('remove'), (_) {
        f
          ..write('packages/demo/pubspec.yaml', 'name: demo\n# removed\n')
          ..write('pubspec.lock', '# changed lock\n');
        return const ProcResult(0, '', '');
      })
      ..on(
        (_, List<String> a) => a.contains('add'),
        ProcResult(
          1,
          <String>[for (int i = 1; i <= 20; i++) 'line $i'].join('\n'),
          '',
        ),
      );

    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step(_kDeclared));

    final Failure? failure = r.getLeft().toNullable();
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure x) => x.isTransient,
        'isTransient',
        isFalse,
      ),
    );
    expect(failure!.message, contains('line 20'));
    expect(failure.message, contains('line 6'));
    expect(failure.message, isNot(contains('line 5\n')));
    expect(failure.message, isNot(contains('line 1\n')));
    expect(ws.read('packages/demo/pubspec.yaml'), pubspec);
    expect(ws.read('pubspec.lock'), lock);
    expect(shell.calls, hasLength(2));
  });

  test('an outage-looking failure is transient (A6)', () async {
    shell.on(
      (_, List<String> a) => a.contains('add'),
      const ProcResult(1, '', 'Could not resolve host: pub.dev'),
    );
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step(_kDeclared));
    final Failure? failure = r.getLeft().toNullable();
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure x) => x.isTransient,
        'isTransient',
        isTrue,
      ),
    );
  });

  group('upgrade:', () {
    const String a4 =
        'name: demo\nversion: 0.1.0\n'
        'dependencies:\n  equatable: ^2.0.0\n  path: ^1.8.0\n'
        'dev_dependencies:\n  args: ^2.4.0\n';

    test('runs pub remove, then one pub add with the upgrade descriptors '
        'before the add descriptors (A4)', () async {
      f.write('packages/demo/pubspec.yaml', a4);
      final Either<Failure, Unit> r = await DepsApplier(ws, host: _kHost).apply(
        step(
          'packages: [demo]\n'
          'deps: {remove: [equatable], add: ["collection:^1.19.0"], '
          'upgrade: ["path:^1.9.0", "args:^2.5.0"]}',
        ),
      );
      expect(r.isRight(), isTrue);
      expect(cmds(), <String>[
        'dart pub remove equatable',
        'dart pub add path:^1.9.0 dev:args:^2.5.0 collection:^1.19.0',
      ]);
      expect(shell.cwds, <String>[
        ws.abs('packages/demo'),
        ws.abs('packages/demo'),
      ]);
    });

    test('an upgrade of a dev dependency passes the dev: prefix so it '
        'stays one (A4)', () async {
      f.write('packages/demo/pubspec.yaml', a4);
      final Either<Failure, Unit> r = await DepsApplier(
        ws,
        host: _kHost,
      ).apply(step('packages: [demo]\ndeps: {upgrade: ["args:^2.5.0"]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), <String>['dart pub add dev:args:^2.5.0']);
    });

    test('an upgrade-only step runs only pub add (A4)', () async {
      f.write('packages/demo/pubspec.yaml', a4);
      final Either<Failure, Unit> r = await DepsApplier(
        ws,
        host: _kHost,
      ).apply(step('packages: [demo]\ndeps: {upgrade: ["path:^1.9.0"]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), <String>['dart pub add path:^1.9.0']);
    });

    test('a version-solving failure puts pubspecs back and returns '
        'the conflict report, never transient (A5)', () async {
      const String demo =
          'name: demo\nversion: 0.1.0\ndependencies:\n  path: ^1.8.0\n';
      f
        ..write('packages/demo/pubspec.yaml', demo)
        ..write(
          'pubspec.yaml',
          'name: root\nworkspace:\n  - packages/demo\n  - packages/b\n',
        )
        ..write(
          'packages/b/pubspec.yaml',
          'name: b\nversion: 0.1.0\ndependencies:\n  path: ">=1.8.0 <1.9.2"\n',
        )
        ..write('pubspec.lock', '# lock\npackages: {}\n');
      final String lock = ws.read('pubspec.lock');
      shell.onCall((_, List<String> a) => a.contains('add'), (_) {
        f
          ..write('packages/demo/pubspec.yaml', 'name: demo\n# changed\n')
          ..write('pubspec.lock', '# changed lock\n');
        return const ProcResult(
          65,
          'Resolving dependencies...\n'
              'Because b depends on path >=1.8.0 <1.9.2 and demo depends on '
              'path ^1.9.2, version solving failed.\n'
              'HTTP 503\n',
          '',
        );
      });

      final Either<Failure, Unit> r = await DepsApplier(
        ws,
        host: _kHost,
      ).apply(step('packages: [demo]\ndeps: {upgrade: ["path:^1.9.2"]}'));

      final Failure? failure = r.getLeft().toNullable();
      expect(
        failure,
        isA<GateFailure>().having(
          (GateFailure x) => x.isTransient,
          'isTransient',
          isFalse,
        ),
      );
      expect(
        failure!.message,
        contains('- packages/b/pubspec.yaml: path >=1.8.0 <1.9.2'),
      );
      expect(ws.read('packages/demo/pubspec.yaml'), demo);
      expect(ws.read('pubspec.lock'), lock);
    });
  });

  test("a package the workspace does not know fails with 'no package <name>' "
      'before any pub call (A1)', () async {
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step('packages: [nope]\ndeps: {add: ["collection:^1.19.0"]}'));
    expect(r.getLeft().toNullable()!.message, 'no package nope');
    expect(shell.calls, isEmpty);
  });

  test(
    'a remove-only step runs pub remove alone and no pub add (A1)',
    () async {
      final Either<Failure, Unit> r = await DepsApplier(
        ws,
        host: _kHost,
      ).apply(step('packages: [demo]\ndeps: {remove: [equatable]}'));
      expect(r.isRight(), isTrue);
      expect(cmds(), <String>['flutter pub remove equatable']);
    },
  );

  test('a failing pub remove, with no solver conflict, fails naming remove '
      "and the package dir with pub's last lines (A6)", () async {
    shell.on(
      (_, List<String> a) => a.contains('remove'),
      const ProcResult(1, 'boom', ''),
    );
    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step(_kDeclared));
    final Failure? failure = r.getLeft().toNullable();
    expect(failure!.message, startsWith('flutter pub remove failed in '));
    expect(failure.message, endsWith(':\nboom'));
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure f) => f.isTransient,
        'isTransient',
        isFalse,
      ),
    );
    expect(cmds(), <String>['flutter pub remove equatable']);
  });

  const String conflictOutput =
      'Resolving dependencies...\n'
      'Because demo depends on x that does not exist.\n'
      'version solving failed\n';

  test('a version-solving failure on pub add is not retried: pubspecs are '
      'restored, version is not rewritten, and the failure names the '
      'transitive conflict (A6)', () async {
    f.write('pubspec.lock', '# lock\npackages: {}\n');
    final String pubspec = ws.read('packages/demo/pubspec.yaml');
    final String lock = ws.read('pubspec.lock');
    shell
      ..onCall((_, List<String> a) => a.contains('remove'), (_) {
        f
          ..write('packages/demo/pubspec.yaml', 'name: demo\n# removed\n')
          ..write('pubspec.lock', '# changed lock\n');
        return const ProcResult(0, '', '');
      })
      ..on(
        (_, List<String> a) => a.contains('add'),
        const ProcResult(1, conflictOutput, ''),
      );

    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step('version: 0.2.0\n$_kDeclared'));

    final Failure? failure = r.getLeft().toNullable();
    expect(
      failure,
      isA<GateFailure>().having(
        (GateFailure f) => f.isTransient,
        'isTransient',
        isFalse,
      ),
    );
    expect(
      failure!.message,
      'flutter pub add failed in packages/demo: version solving failed (a plan '
      'defect, not an outage)\nNo other pubspec lists collection, fuzz_support; '
      "the conflict is transitive: see pub's output.\npub:\n"
      'Because demo depends on x that does not exist.\n'
      'version solving failed\n',
    );
    expect((failure as GateFailure).isTransient, isFalse);
    expect(cmds(), <String>[
      'flutter pub remove equatable',
      'flutter pub add collection:^1.19.0 dev:fuzz_support:any',
    ]);
    expect(ws.read('packages/demo/pubspec.yaml'), pubspec);
    expect(ws.read('packages/demo/pubspec.yaml'), contains('version: 0.1.0'));
    expect(ws.read('pubspec.lock'), lock);
  });

  test('a version-solving failure lists the other pubspecs that pin the '
      'names, and no transitive note (A6)', () async {
    f
      ..write(
        'pubspec.yaml',
        'name: root\nworkspace:\n  - packages/demo\n  - packages/b\n',
      )
      ..write(
        'packages/b/pubspec.yaml',
        'name: b\nversion: 0.1.0\ndependencies:\n  collection: ^1.0.0\n',
      );
    shell.on(
      (_, List<String> a) => a.contains('add'),
      const ProcResult(1, conflictOutput, ''),
    );

    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step(_kDeclared));

    expect(
      r.getLeft().toNullable()!.message,
      'flutter pub add failed in packages/demo: version solving failed (a plan '
      'defect, not an outage)\nOther pubspecs that list collection, '
      'fuzz_support:\n- packages/b/pubspec.yaml: collection ^1.0.0\npub:\n'
      'Because demo depends on x that does not exist.\n'
      'version solving failed\n',
    );
  });

  test('a version-solving failure with no Because line quotes the last 15 '
      'lines of pub output (A6)', () async {
    final String output = <String>[
      for (int i = 1; i <= 20; i++) 'line $i',
      'version solving failed',
    ].join('\n');
    shell.on(
      (_, List<String> a) => a.contains('add'),
      ProcResult(1, output, ''),
    );

    final Either<Failure, Unit> r = await DepsApplier(
      ws,
      host: _kHost,
    ).apply(step(_kDeclared));

    final String message = r.getLeft().toNullable()!.message;
    expect(message, contains('\npub:\nline 7\nline 8\n'));
    expect(message, isNot(contains('line 6')));
    expect(message, endsWith('line 20\nversion solving failed'));
  });
}
