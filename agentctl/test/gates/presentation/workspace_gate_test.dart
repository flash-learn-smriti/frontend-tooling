import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:test/test.dart';

import '../../_fixture.dart';
import '../../_gate_workspace.dart';
import '../../support/host_profiles.dart';

const String _kAgentctlLcov = 'SF:lib/a.dart\nDA:1,1\nDA:2,0\nend_of_record\n';

void main() {
  late GateWorkspace g;
  late String base;

  setUp(() async {
    g = await GateWorkspace.create();
    base = await g.git(<String>['rev-parse', 'HEAD']);
  });
  tearDown(() => g.dispose());

  test('a workspace with no package that has a test/ directory is a '
      'GateError', () async {
    g.write(
      'pubspec.yaml',
      'name: frontend\nworkspace:\n  - packages/notest\n',
    );
    await g.commit('no tests');
    base = await g.git(<String>['rev-parse', 'HEAD']);

    expect(
      workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base),
      throwsA(
        isA<GateError>().having(
          (GateError e) => e.message,
          'message',
          'no packages with a test/ directory',
        ),
      ),
    );
  });

  test('a host whose only tested package is agentctl is gated without '
      'other packages', () async {
    useProfile(const HostProfile(agentctlDir: 'agentctl'));
    g
      ..write('pubspec.yaml', 'name: tooling\nworkspace:\n  - agentctl\n')
      ..write('agentctl/pubspec.yaml', 'name: agentctl\n')
      ..write('agentctl/test/a_test.dart', 'void main() {}\n');
    await g.commit('only agentctl');
    base = await g.git(<String>['rev-parse', 'HEAD']);

    final GateResult r = await workspaceGate(
      g.ws,
      gitFor(g.ws),
      'chain-gate',
      base,
      skipStatic: true,
    );

    expect(r.ok, isTrue, reason: r.summary);
    expect(r.data['packages_run'], 0);
  });

  test('a second run with an unchanged cache reruns no package and lists '
      'each as cached', () async {
    final Directory cacheDir = Directory.systemTemp.createTempSync(
      'wsg_cache_',
    );
    addTearDown(() => cacheDir.deleteSync(recursive: true));
    Future<GateResult> gate({bool noCache = false}) => workspaceGate(
      g.ws,
      gitFor(g.ws),
      'chain-gate',
      base,
      cache: GateCache(cacheDir.path, '01', files: g.ws.files),
      noCache: noCache,
    );

    await gate();
    final int firstRuns = g.shell.packagesRun.length;
    expect(firstRuns, 4);

    final GateResult second = await gate();
    expect(g.shell.packagesRun.length, firstRuns);
    expect(second.data['packages_run'], 0);
    expect(second.data['cached'], <String>[
      'apps/smriti',
      'packages/core',
      'packages/demo',
      'packages/other',
    ]);
  });

  test(
    'noCache reruns every package even when the cache holds a pass',
    () async {
      final Directory cacheDir = Directory.systemTemp.createTempSync(
        'wsg_cache_',
      );
      addTearDown(() => cacheDir.deleteSync(recursive: true));
      Future<GateResult> gate({bool noCache = false}) => workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: GateCache(cacheDir.path, '01', files: g.ws.files),
        noCache: noCache,
      );

      await gate();
      final GateResult forced = await gate(noCache: true);

      expect(g.shell.packagesRun.length, 8);
      expect(forced.data['packages_run'], 4);
      expect(forced.data['cached'], <String>[]);
    },
  );

  group('the agentctl suite', () {
    Directory cacheDirectory() {
      final Directory cacheDir = Directory.systemTemp.createTempSync(
        'wsg_agentctl_',
      );
      addTearDown(() => cacheDir.deleteSync(recursive: true));
      return cacheDir;
    }

    Future<GateResult> gate(Directory cacheDir) => workspaceGate(
      g.ws,
      gitFor(g.ws),
      'chain-gate',
      base,
      cache: GateCache(cacheDir.path, '01', files: g.ws.files),
    );

    test('an unchanged hash with a stored lcov is not run again and is left '
        'out of packages_run', () async {
      final Directory cacheDir = cacheDirectory();
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
      g.shell.lcov['tool/agentctl'] = _kAgentctlLcov;

      final GateResult first = await gate(cacheDir);
      expect(first.data['packages_run'], 5);
      expect(g.shell.dartTests, hasLength(1));

      final GateResult second = await gate(cacheDir);

      expect(g.shell.dartTests, hasLength(1));
      expect(second.data['packages_run'], 0);
      expect(second.data['cached'], contains('tool/agentctl'));
    });

    test(
      'a changed hash runs the suite again and counts it in packages_run',
      () async {
        final Directory cacheDir = cacheDirectory();
        g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
        g.shell.lcov['tool/agentctl'] = _kAgentctlLcov;
        await gate(cacheDir);
        expect(g.shell.dartTests, hasLength(1));

        g.write('tool/agentctl/lib/a.dart', 'int a() => 2;\n');
        final GateResult changed = await gate(cacheDir);

        expect(g.shell.dartTests, hasLength(2));
        expect(changed.data['packages_run'], 1);
        expect(changed.data['cached'], <String>[
          'apps/smriti',
          'packages/core',
          'packages/demo',
          'packages/other',
        ]);
      },
    );

    test('when every agentctl failure predates the base, the failures are '
        'dropped and the agentctl coverage is read again', () async {
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
      g.shell.lcov['tool/agentctl'] = _kAgentctlLcov;
      g.shell.failing['tool/agentctl'] = <String>['agentctl adds'];

      final GateResult r = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        coverageFloor: 40,
        atBase: (Map<String, List<String>> files) async => <String, TestRun>{
          'tool/agentctl': TestRun(
            1,
            <TestOutcome>[
              TestOutcome('agentctl adds', 'test/x_test.dart')
                ..result = 'failure',
            ],
            const <String>[],
            '',
          ),
        },
      );

      expect(r.data['checks'], containsPair('test', true));
      expect(r.data['failing_at_base'], <String, List<String>>{
        'tool/agentctl': <String>['agentctl adds'],
      });
      expect(r.data.containsKey('failing_packages'), isFalse);
      expect(r.data['agentctl_coverage'], '50.0% (1/2 lines), floor 40.0%');
      expect(r.summary, endsWith('agentctl coverage 50.0% (floor 40.0%)'));
    });

    test('a failure that still fails at base keeps agentctl coverage absent '
        'and is reported under failing_packages', () async {
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
      g.shell.lcov['tool/agentctl'] = _kAgentctlLcov;
      g.shell.failing['tool/agentctl'] = <String>['agentctl adds'];

      final GateResult r = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        coverageFloor: 40,
        atBase: (Map<String, List<String>> files) async => <String, TestRun>{},
      );

      expect(r.data['checks'], containsPair('test', false));
      expect(r.data['failing_packages'], <String, List<String>>{
        'tool/agentctl': <String>['agentctl adds'],
      });
      expect(r.data.containsKey('failing_at_base'), isFalse);
      expect(r.data.containsKey('agentctl_coverage'), isFalse);
    });
  });
}
