import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../_gate_workspace.dart';

const String _kDemo = 'int demo() {\n  var a = 1;\n  a++;\n  return a;\n}\n';
const String _kLcov =
    'SF:lib/demo.dart\nDA:1,1\nDA:2,1\nDA:3,1\nDA:4,1\nend_of_record\n';

void main() {
  late GateWorkspace g;
  late Directory cacheDir;
  late String base;

  setUp(() async {
    g = await GateWorkspace.create();
    cacheDir = Directory.systemTemp.createTempSync('gate_cache_');
    base = await g.git(<String>['rev-parse', 'HEAD']);
  });
  tearDown(() {
    g.dispose();
    cacheDir.deleteSync(recursive: true);
  });

  GateCache cache() => GateCache(cacheDir.path, '01', files: g.ws.files);

  Future<String> hash(String dir) => inputHash(
    g.ws,
    GitRepository(g.ws, InfraRetry(clock: const SystemClock())),
    dir,
  );

  group('inputHash', () {
    test('is the same for the same tree', () async {
      // lint-allow: smriti/vacuous-asserts — determinism check: two separately built hashes of the same tree must match
      expect(await hash('packages/demo'), await hash('packages/demo'));
    });

    for (final (String what, String path) in <(String, String)>[
      ('the package', 'packages/demo/lib/demo.dart'),
      ('a package it depends on', 'packages/core/lib/core.dart'),
      ('a package it depends on, transitively', 'packages/core/lib/core.dart'),
      ('the lockfile', 'pubspec.lock'),
      ('the root pubspec', 'pubspec.yaml'),
      ('the analysis options', 'analysis_options.yaml'),
      ('the app assets', 'apps/smriti/assets/fonts/f.ttf'),
      ('the agentctl config', 'tool/agentctl/config.yaml'),
    ]) {
      test('changes when $what changes', () async {
        final String dir = what.endsWith('transitively')
            ? 'apps/smriti'
            : 'packages/demo';
        final String before = await hash(dir);
        g.write(path, 'changed\n');
        expect(await hash(dir), isNot(before));
      });
    }

    test('changes for a file the package gained, tracked or not', () async {
      final String before = await hash('packages/demo');
      g.write('packages/demo/test/new_test.dart', '// new\n');
      expect(await hash('packages/demo'), isNot(before));
    });

    test('does not change when an unrelated package changes', () async {
      final String before = await hash('packages/demo');
      g
        ..write('packages/other/lib/other.dart', 'int other() => 2;\n')
        ..write('packages/notest/lib/notest.dart', 'int x() => 2;\n')
        ..write('packages/demo/coverage/lcov.info', 'SF:x\n');
      expect(await hash('packages/demo'), before);
    });

    test(
      'does not depend on commits: committing the same tree keeps it',
      () async {
        g.write('packages/demo/lib/demo.dart', _kDemo);
        final String before = await hash('packages/demo');
        await g.commit('same tree');
        expect(await hash('packages/demo'), before);
      },
    );
  });

  group('dependencyClosure', () {
    test('lists the workspace packages a package depends on, transitively', () {
      expect(dependencyClosure(g.ws, 'apps/smriti'), <String>[
        'packages/core',
        'packages/demo',
      ]);
      expect(dependencyClosure(g.ws, 'packages/demo'), <String>[
        'packages/core',
      ]);
      expect(dependencyClosure(g.ws, 'packages/other'), isEmpty);
    });

    test('counts a workspace package named under dev_dependencies', () {
      g.write(
        'packages/other/pubspec.yaml',
        'name: other\ndev_dependencies:\n  core: any\n',
      );
      expect(dependencyClosure(g.ws, 'packages/other'), <String>[
        'packages/core',
      ]);
    });

    test('ignores dependencies that are not workspace packages', () {
      g.write(
        'packages/demo/pubspec.yaml',
        'name: demo\ndependencies:\n  http: any\n',
      );
      expect(dependencyClosure(g.ws, 'packages/demo'), isEmpty);
    });

    test('ends on a cycle and lists the other package once', () {
      g
        ..write(
          'packages/core/pubspec.yaml',
          'name: core\ndependencies:\n  demo: any\n',
        )
        ..write(
          'packages/demo/pubspec.yaml',
          'name: demo\ndependencies:\n  core: any\n',
        );
      expect(dependencyClosure(g.ws, 'packages/demo'), <String>[
        'packages/core',
      ]);
      expect(dependencyClosure(g.ws, 'packages/core'), <String>[
        'packages/demo',
      ]);
    });

    test('a package with a malformed pubspec contributes no edges', () {
      g.write('packages/core/pubspec.yaml', 'name: [unclosed\n');
      expect(dependencyClosure(g.ws, 'packages/demo'), isEmpty);
    });

    test('a package without a pubspec has an empty closure', () {
      expect(dependencyClosure(g.ws, 'packages/missing'), isEmpty);
    });
  });

  group('the chain gate with a cache', () {
    test('a second run with nothing changed runs no flutter test and '
        'reports every package as cached', () async {
      final GateResult first = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      expect(first.ok, isTrue, reason: first.summary);
      expect(g.shell.flutter, hasLength(4));
      g.shell.flutter.clear();

      final GateResult second = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );

      expect(second.ok, isTrue, reason: second.summary);
      expect(g.shell.flutter, isEmpty);
      expect(second.data['cached'], <String>[
        'apps/smriti',
        'packages/core',
        'packages/demo',
        'packages/other',
      ]);
      expect(second.data['packages_run'], 0);
    });

    test(
      'changing packages/core re-runs every package that depends on it',
      () async {
        await workspaceGate(
          g.ws,
          gitFor(g.ws),
          'chain-gate',
          base,
          cache: cache(),
        );
        g.shell.flutter.clear();
        g.write('packages/core/lib/core.dart', 'int core() => 2;\n');

        final GateResult r = await workspaceGate(
          g.ws,
          gitFor(g.ws),
          'chain-gate',
          base,
          cache: cache(),
        );

        expect(g.shell.packagesRun, <String>[
          'apps/smriti',
          'packages/core',
          'packages/demo',
        ]);
        expect(r.data['cached'], <String>['packages/other']);
      },
    );

    test('a failed package is never cached', () async {
      g.shell.failing['packages/other'] = <String>['other fails'];
      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      g.shell.flutter.clear();

      final GateResult r = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );

      expect(g.shell.packagesRun, <String>['packages/other']);
      expect(r.ok, isFalse);
      expect(r.data['cached'], <String>[
        'apps/smriti',
        'packages/core',
        'packages/demo',
      ]);
    });

    test('--no-cache runs everything, and still records what passed', () async {
      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      g.shell.flutter.clear();

      final GateResult r = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
        noCache: true,
      );
      expect(g.shell.flutter, hasLength(4));
      expect(r.data['cached'], isEmpty);
      g.shell.flutter.clear();

      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      expect(g.shell.flutter, isEmpty);
    });

    test('a package cached without coverage reruns once the chain '
        'touches it, then is reused with coverage', () async {
      g.write('packages/demo/lib/demo.dart', _kDemo);
      g.shell.lcov['packages/demo'] = _kLcov;
      final String changed = await g.commit('change demo');

      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        changed,
        cache: cache(),
      );
      g.shell.flutter.clear();

      final GateResult second = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      expect(g.shell.packagesRun, <String>['packages/demo']);
      expect(g.shell.flutter.single.coverage, isTrue);
      expect(second.data['diff_coverage'], '100% (4/4 lines)');
      g.shell.flutter.clear();

      final GateResult third = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      expect(g.shell.flutter, isEmpty);
      expect(third.data['diff_coverage'], '100% (4/4 lines)');
      expect(third.data['cached'], contains('packages/demo'));
    });

    test('a cached package whose saved coverage is gone runs again', () async {
      g.write('packages/demo/lib/demo.dart', _kDemo);
      g.shell.lcov['packages/demo'] = _kLcov;
      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      for (final File f
          in cacheDir.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.json')) {
          f.deleteSync();
        }
      }
      g.shell.flutter.clear();

      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );

      expect(g.shell.packagesRun, <String>['packages/demo']);
    });

    test('lint, format and docs run every time', () async {
      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );
      g.shell.others.clear();
      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );

      final List<String> tools = <String>[
        for (final (String exe, List<dynamic> args) in g.shell.others)
          '$exe ${args.first}',
      ];
      expect(tools, orderedEquals(<String>['just lint', 'dart format']));
    });

    test('caches are per chain', () async {
      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: GateCache(cacheDir.path, '01', files: g.ws.files),
      );
      g.shell.flutter.clear();

      await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: GateCache(cacheDir.path, '02', files: g.ws.files),
      );

      expect(g.shell.flutter, hasLength(4));
    });

    test('a damaged cache file is a cache miss, not an error', () async {
      File(p.join(cacheDir.path, '01.json')).writeAsStringSync('{not json');

      final GateResult r = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: cache(),
      );

      expect(r.ok, isTrue, reason: r.summary);
      expect(g.shell.flutter, hasLength(4));
    });
  });
}
