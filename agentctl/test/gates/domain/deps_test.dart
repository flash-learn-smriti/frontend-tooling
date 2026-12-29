import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/deps.dart';
import 'package:agentctl/src/workspace/data/io/io_file_store.dart';
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../support/recording_shell.dart';

const MapHostEnvironment _kHost = MapHostEnvironment(<String, String>{
  'PATH': '/host/bin:/host/sbin',
});

void main() {
  late Fixture f;
  setUp(() async => f = await Fixture.create());
  tearDown(() => f.dispose());

  GitRepository git() =>
      GitRepository(f.ws, InfraRetry(clock: const SystemClock()));

  void demo(String deps) => f.write(
    'packages/demo/pubspec.yaml',
    'name: demo\nversion: 0.1.0\n$deps',
  );

  group('pubspecProblems', () {
    test('a version bump and new version constraints pass', () async {
      f.write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.2.0\ndependencies:\n'
            '  collection: ^1.19.0\n  meta: ">=1.0.0 <2.0.0"\n  args: any\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), isEmpty);
    });

    test('sdk, workspace and sibling path dependencies pass', () async {
      f.write('packages/core/pubspec.yaml', 'name: core\n');
      demo(
        'dependencies:\n'
        '  flutter: {sdk: flutter}\n'
        '  core: {path: ../core}\n'
        '  test_support: {workspace: true}\n'
        'dev_dependencies:\n'
        '  flutter_test:\n    sdk: flutter\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), isEmpty);
    });

    for (final (String name, String entry) in <(String, String)>[
      ('git', '  evil:\n    git: https://example.com/x.git\n'),
      (
        'hosted url',
        '  evil:\n    hosted: https://example.com\n    version: ^1.0.0\n',
      ),
      ('path outside the workspace', '  evil: {path: ../../outside}\n'),
    ]) {
      test('a $name dependency is a problem naming it', () async {
        demo('dependencies:\n$entry');
        expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
          contains('packages/demo/pubspec.yaml: dependencies.evil'),
        ]);
      });
    }

    test('a path is resolved, not compared as a string', () async {
      final Directory outside = Directory.systemTemp.createTempSync(
        'agentctl_out_',
      );
      addTearDown(() => outside.deleteSync(recursive: true));
      File(p.join(outside.path, 'pubspec.yaml')).writeAsStringSync('name: x\n');
      Link(f.ws.abs('packages/x')).createSync(outside.path);
      demo('dependencies:\n  x: {path: ../x}\n');
      expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
        contains('dependencies.x'),
      ]);
    });

    test('a changed entry is checked; an unchanged one is not', () async {
      demo('dev_dependencies:\n  old:\n    git: https://example.com/old.git\n');
      await f.git(<String>['commit', '-qam', 'a human added it']);
      f.write(
        'packages/demo/pubspec.yaml',
        'name: demo\nversion: 0.2.0\n'
            'dev_dependencies:\n  old:\n    git: https://example.com/old.git\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), isEmpty);
      demo('dev_dependencies:\n  old:\n    git: https://example.com/new.git\n');
      expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
        contains('dev_dependencies.old'),
      ]);
    });

    test('a new dependency_overrides section is a problem', () async {
      demo('dependency_overrides:\n  collection: ^1.18.0\n');
      expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
        contains('dependency_overrides'),
      ]);
    });

    test('a root pubspec change is a problem', () async {
      f.write('pubspec.yaml', 'name: root\nworkspace: [packages/demo]\n');
      expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
        startsWith('pubspec.yaml'),
      ]);
    });

    test(
      'a pubspec_overrides.yaml is a problem, even an ignored one',
      () async {
        f
          ..write('.gitignore', 'pubspec_overrides.yaml\n')
          ..write(
            'packages/demo/pubspec_overrides.yaml',
            'dependency_overrides:\n  collection: ^1.18.0\n',
          );
        expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
          startsWith('packages/demo/pubspec_overrides.yaml'),
        ]);
      },
    );

    test('a new package with a git dependency is a problem', () async {
      f.write(
        'packages/fresh/pubspec.yaml',
        'name: fresh\ndependencies:\n  evil:\n    git: https://example.com/x\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
        contains('packages/fresh/pubspec.yaml: dependencies.evil'),
      ]);
    });

    group('tool/agentctl', () {
      void agentctl(String entry) => f.write(
        'tool/agentctl/pubspec.yaml',
        'name: agentctl\nversion: 0.2.0\ndependencies:\n$entry',
      );

      test(
        'under the flag a path dependency is a problem naming it (A15)',
        () async {
          agentctl('  evil: {path: ../../../outside}\n');
          expect(
            await pubspecProblems(f.ws, selfHosting: true, git: git()),
            <Matcher>[
              contains('tool/agentctl/pubspec.yaml: dependencies.evil'),
            ],
          );
        },
      );

      test(
        'under the flag a git dependency is a problem naming it (A15)',
        () async {
          agentctl('  evil:\n    git: https://example.com/x.git\n');
          expect(
            await pubspecProblems(f.ws, selfHosting: true, git: git()),
            <Matcher>[
              contains('tool/agentctl/pubspec.yaml: dependencies.evil'),
            ],
          );
        },
      );

      test(
        '(guard) without the flag it does not read tool/agentctl/pubspec.yaml '
        '(A28)',
        () async {
          agentctl('  evil: {path: ../../../outside}\n');
          expect(await pubspecProblems(f.ws, git: git()), isEmpty);
        },
      );
    });

    test(
      'a dependency that is neither a constraint nor a source is a problem',
      () async {
        demo('dependencies:\n  x: 5\n');
        expect(await pubspecProblems(f.ws, git: git()), <String>[
          'packages/demo/pubspec.yaml: dependencies.x (not a version constraint or a source)',
        ]);
      },
    );

    test('an empty dependency entry passes', () async {
      demo('dependencies:\n  x:\n');
      expect(await pubspecProblems(f.ws, git: git()), isEmpty);
    });

    test('an sdk other than flutter or dart is an sdk source', () async {
      demo('dependencies:\n  x: {sdk: other}\n');
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: dependencies.x (sdk source)',
      ]);
    });

    test('a workspace key that is not true is an unsupported source', () async {
      demo('dependencies:\n  x: {workspace: false}\n');
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: dependencies.x (unsupported source)',
      ]);
    });

    test('a path to a missing directory names the code roots', () async {
      demo('dependencies:\n  x: {path: ../nowhere}\n');
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: dependencies.x (path outside apps/ and packages/)',
      ]);
    });

    test('problems come in section order, then entry order', () async {
      demo(
        'dependencies:\n'
        '  a:\n    git: https://example.com/a.git\n'
        '  b:\n    hosted: https://example.com\n    version: ^1.0.0\n'
        'dev_dependencies:\n'
        '  c: {path: ../../outside}\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: dependencies.a (git source)',
        'packages/demo/pubspec.yaml: dependencies.b (hosted source)',
        'packages/demo/pubspec.yaml: dev_dependencies.c (path outside apps/ and packages/)',
      ]);
    });

    test('a new dependency_overrides section is reported before its entries', () async {
      demo(
        'dependency_overrides:\n  evil:\n    git: https://example.com/x.git\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: a new dependency_overrides section',
        'packages/demo/pubspec.yaml: dependency_overrides.evil (git source)',
      ]);
    });

    test('an existing dependency_overrides section may change, but a new bad entry is still a problem', () async {
      demo('dependency_overrides:\n  collection: ^1.18.0\n');
      await f.git(<String>['commit', '-qam', 'a human added overrides']);
      demo(
        'dependency_overrides:\n  collection: ^1.18.0\n'
        '  meta:\n    git: https://example.com/meta.git\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: dependency_overrides.meta (git source)',
      ]);
    });

    test('a section that is not a map is a problem', () async {
      demo('dependencies: foo\n');
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/pubspec.yaml: dependencies (not a map)',
      ]);
    });

    test('a path dependency of an unchanged package is checked too', () async {
      f.write(
        'packages/demo/vendor/lib2/pubspec.yaml',
        'name: lib2\nversion: 0.1.0\n',
      );
      demo('dependencies:\n  lib2: {path: vendor/lib2}\n');
      await f.git(<String>['add', '.']);
      await f.git(<String>['commit', '-qm', 'vendor a path package']);
      f.write(
        'packages/demo/vendor/lib2/pubspec.yaml',
        'name: lib2\nversion: 0.1.0\n'
            'dependencies:\n  evil:\n    git: https://example.com/x.git\n',
      );
      expect(await pubspecProblems(f.ws, git: git()), <String>[
        'packages/demo/vendor/lib2/pubspec.yaml: dependencies.evil (git source)',
      ]);
    });

    test('an unparsable pubspec is a problem, not "no dependencies"', () async {
      demo('dependencies: [\n');
      expect(await pubspecProblems(f.ws, git: git()), <Matcher>[
        startsWith('packages/demo/pubspec.yaml'),
      ]);
    });
  });

  group('dependenciesStale', () {
    final DateTime now = DateTime.now();

    void age(String rel, DateTime t) =>
        File(f.ws.abs(rel)).setLastModifiedSync(t);

    setUp(() {
      f.write('.dart_tool/package_config.json', '{}');
      age(
        '.dart_tool/package_config.json',
        now.subtract(const Duration(hours: 2)),
      );
      age('packages/demo/pubspec.yaml', now.subtract(const Duration(hours: 3)));
      age('apps/smriti/pubspec.yaml', now.subtract(const Duration(hours: 3)));
    });

    test('a config newer than every spec is fresh', () {
      expect(dependenciesStale(f.ws), isFalse);
    });

    test('a missing package config is stale', () {
      File(f.ws.abs('.dart_tool/package_config.json')).deleteSync();
      expect(dependenciesStale(f.ws), isTrue);
    });

    test('a package pubspec newer than the config is stale', () {
      age('packages/demo/pubspec.yaml', now);
      expect(dependenciesStale(f.ws), isTrue);
    });

    test('a pubspec.lock newer than the config is stale', () {
      f.write('pubspec.lock', '');
      age('pubspec.lock', now);
      expect(dependenciesStale(f.ws), isTrue);
    });

    test('a workspace member is checked only when the root lists it', () {
      f
        ..write('pubspec.yaml', 'name: root\nworkspace:\n  - tool/agentctl\n')
        ..write('tool/agentctl/pubspec.yaml', 'name: agentctl\n');
      age('pubspec.yaml', now.subtract(const Duration(hours: 3)));
      age('tool/agentctl/pubspec.yaml', now.subtract(const Duration(hours: 3)));
      expect(dependenciesStale(f.ws), isFalse);
      age('tool/agentctl/pubspec.yaml', now);
      expect(dependenciesStale(f.ws), isTrue);
    });

    test('a newer pubspec outside the workspace list is ignored', () {
      f.write('tool/agentctl/pubspec.yaml', 'name: agentctl\n');
      age('tool/agentctl/pubspec.yaml', now);
      expect(dependenciesStale(f.ws), isFalse);
    });
  });

  group('deps', () {
    late RecordingShell shell;
    late Workspace ws;
    setUp(() {
      shell = RecordingShell(passThrough: (String exe, _) => exe == 'git');
      ws = Workspace(f.dir.path, shell, files: const IoFileStore());
      f.write('.dart_tool/hooks_runner/shared/sqlite3/download-1/lib.so', '');
    });

    bool pubGet((String, List<dynamic>) c) =>
        c.$1 == 'flutter' && c.$2.join(' ') == 'pub get';

    test('runs no pub get when a pubspec has a problem', () async {
      demo('dependencies:\n  evil:\n    git: https://example.com/x.git\n');
      final GateResult r = await deps(
        ws,
        sdk: '/sdk',
        host: _kHost,
        git: git(),
        clock: const SystemClock(),
      );
      expect(r.ok, isFalse);
      expect(r.data['problems'], <Matcher>[contains('dependencies.evil')]);
      expect(shell.calls.where(pubGet), isEmpty);
    });

    test(
      'resolves with the SDK first on PATH when every change is allowed',
      () async {
        demo('dependencies:\n  collection: ^1.19.0\n');
        final GateResult r = await deps(
          ws,
          sdk: '/sdk',
          host: _kHost,
          git: git(),
          clock: const SystemClock(),
        );
        expect(r.ok, isTrue);
        expect(r.summary, 'Dependencies resolved.');
        expect(shell.calls.where(pubGet), hasLength(1));
        expect(
          shell.envs[shell.calls.indexWhere(pubGet)]['PATH'],
          equals('/sdk/bin:/host/bin:/host/sbin'),
        );
      },
    );

    test('a failed pub get reports the tail of its output', () async {
      shell.on(
        (String exe, _) => exe == 'flutter',
        ProcResult(
          1,
          <String>[for (int i = 1; i <= 30; i++) 'line $i'].join('\n'),
          '',
        ),
      );
      final GateResult r = await deps(
        ws,
        sdk: '/sdk',
        host: _kHost,
        git: git(),
        clock: const SystemClock(),
      );
      expect(r.ok, isFalse);
      final String tail = r.data['tail']! as String;
      expect(tail, startsWith('line 16\n'));
      expect(tail, endsWith('line 30'));
    });
  });
}
