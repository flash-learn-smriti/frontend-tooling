import 'dart:io';

import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/gate_cache.dart';
import 'package:agentctl/src/gates/domain/human_only_failures.dart';
import 'package:agentctl/src/gates/presentation/workspace_gate.dart';
import 'package:test/test.dart';

import '_fixture.dart';
import '_gate_workspace.dart';

const _demo = 'int demo() {\n  var a = 1;\n  a++;\n  return a;\n}\n';
const _demoLcov =
    'SF:lib/demo.dart\nDA:1,1\nDA:2,1\nDA:3,0\nDA:4,1\nend_of_record\n';

void main() {
  late GateWorkspace g;
  late String base;

  setUp(() async {
    g = await GateWorkspace.create();
    base = await g.git(['rev-parse', 'HEAD']);
  });
  tearDown(() => g.dispose());

  test('with cores 8 and 6 blocking packages, exactly 4 run at once and every '
      'package runs once (A14)', () async {
    g.package('a');
    g.package('b');
    g.write(
      'pubspec.yaml',
      'name: frontend\nworkspace:\n  - packages/core\n  - packages/demo\n'
          '  - packages/other\n  - packages/a\n  - packages/b\n'
          '  - apps/smriti\n  - tool/agentctl\n',
    );
    await g.commit('more packages');
    base = await g.git(['rev-parse', 'HEAD']);
    await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base, cores: 8);

    expect(g.shell.peakConcurrent, 4);
    expect(g.shell.packagesRun.toSet().length, g.shell.packagesRun.length);
    expect(g.shell.packagesRun.length, 6);
    expect(g.shell.flutter.first.args, contains('--concurrency=2'));
  });

  test('tests every package with a test/ directory once, under CI=false, and '
      'never runs just test', () async {
    await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

    expect(g.shell.packagesRun, [
      'apps/smriti',
      'packages/core',
      'packages/demo',
      'packages/other',
    ]);
    for (final c in g.shell.flutter) {
      expect(c.env, {'CI': 'false'}, reason: c.package);
      expect(
        c.args,
        containsAll(['test', '--no-pub', '--reporter', 'json']),
        reason: c.package,
      );
    }
    expect(
      g.shell.others.where((c) => c.$1 == 'just' && c.$2.first == 'test'),
      isEmpty,
    );
  });

  test('a touched package runs once, with coverage; an untouched one once, '
      'without', () async {
    g.write('packages/demo/lib/demo.dart', _demo);
    g.shell.lcov['packages/demo'] = _demoLcov;

    await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

    expect(
      {for (final c in g.shell.flutter) c.package: c.coverage},
      {
        'apps/smriti': false,
        'packages/core': false,
        'packages/demo': true,
        'packages/other': false,
      },
    );
    expect(g.shell.flutter, hasLength(4));
  });

  test('a failing package is named with its failing tests', () async {
    g.shell.failing['packages/core'] = ['core adds', 'core subtracts'];
    g.shell.failing['packages/other'] = [];

    final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

    expect(r.ok, isFalse);
    expect(r.data['checks'], containsPair('test', false));
    expect(r.data['failing_packages'], {
      'packages/core': ['core adds', 'core subtracts'],
      'packages/other': <String>[],
    });
    expect(r.details['test'], isNotEmpty);
    expect(r.summary, contains('test'));
  });

  test('diff coverage counts the lines the touched package hit', () async {
    g.write('packages/demo/lib/demo.dart', _demo);
    g.shell.lcov['packages/demo'] = _demoLcov;

    final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

    expect(r.data['diff_coverage'], '75% (3/4 lines)');
    expect(r.data['checks'], containsPair('coverage', false));
    expect(r.data['uncovered'], ['packages/demo/lib/demo.dart: 3']);
  });

  test(
    'an unloaded browser-only file is not uncovered, a plain one is',
    () async {
      g.write(
        'packages/demo/lib/web_demo.dart',
        "import 'dart:js_interop';\n$_demo",
      );
      g.write('packages/demo/lib/demo.dart', _demo);
      g.shell.lcov['packages/demo'] = '';

      final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

      expect(r.data['uncovered'], ['packages/demo/lib/demo.dart: 1-4']);
    },
  );

  test('a touched package whose tests fail is a coverage failure', () async {
    g.write('packages/demo/lib/demo.dart', _demo);
    g.shell.failing['packages/demo'] = ['demo works'];

    final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

    expect(r.data['checks'], containsPair('coverage', false));
    expect(r.data['checks'], containsPair('test', false));
    expect(
      (r.details['coverage']! as Map)['failures'].toString(),
      contains('packages/demo: tests failed'),
    );
  });

  test('a clean workspace passes with the coverage it measured', () async {
    g.write('packages/demo/lib/demo.dart', _demo);
    g.shell.lcov['packages/demo'] =
        'SF:lib/demo.dart\nDA:1,1\nDA:2,1\nDA:3,1\nDA:4,1\nend_of_record\n';

    final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

    expect(r.ok, isTrue, reason: r.summary);
    expect(r.summary, contains('100%'));
    expect(r.data['packages_run'], 4);
  });

  group('failures that predate the chain', () {
    TestRun run(List<String> failing) => TestRun(
      1,
      [
        for (final n in failing)
          TestOutcome(n, 'test/x_test.dart')..result = 'failure',
      ],
      const [],
      '',
    );

    Future<GateResult> gate({
      Future<Map<String, TestRun>> Function(Map<String, List<String>>)? atBase,
    }) => workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base, atBase: atBase);

    test('a failing test that also fails at base is under failing_at_base and '
        'the test check passes (A26)', () async {
      g.shell.failing['packages/core'] = ['core adds'];

      final r = await gate(
        atBase: (_) async => {
          'packages/core': run(['core adds']),
        },
      );

      expect(r.data['checks'], containsPair('test', true));
      expect(r.data['failing_at_base'], {
        'packages/core': ['core adds'],
      });
      expect(r.data.containsKey('failing_packages'), isFalse);
    });

    test('one old and one new failure in a package leave only the new one '
        'failing (A26)', () async {
      g.shell.failing['packages/core'] = ['core adds', 'core new'];

      final r = await gate(
        atBase: (_) async => {
          'packages/core': run(['core adds']),
        },
      );

      expect(r.data['checks'], containsPair('test', false));
      expect(r.data['failing_packages'], {
        'packages/core': ['core new'],
      });
      expect(r.data['failing_at_base'], {
        'packages/core': ['core adds'],
      });
    });

    test('a failing test that passes at base still fails the test check '
        '(A26)', () async {
      g.shell.failing['packages/core'] = ['core adds'];
      var asked = 0;

      final r = await gate(
        atBase: (_) async {
          asked++;
          return {
            'packages/core': run(['core other']),
          };
        },
      );

      expect(asked, 1);
      expect(r.data['checks'], containsPair('test', false));
      expect(r.data['failing_packages'], {
        'packages/core': ['core adds'],
      });
      expect(r.data.containsKey('failing_at_base'), isFalse);
    });

    test("atBase is asked only for the failing packages' failing test files "
        '(A26)', () async {
      g.shell.failing['packages/core'] = ['core adds'];
      final asked = <Map<String, List<String>>>[];

      await gate(
        atBase: (files) async {
          asked.add(files);
          return {};
        },
      );

      expect(asked, [
        {
          'packages/core': ['test/x_test.dart'],
        },
      ]);
    });

    test(
      'a package that failed to compile at HEAD fails as today (A26)',
      () async {
        g.shell.failing['packages/core'] = ['loading test/x_test.dart'];

        final r = await gate(
          atBase: (_) async => {
            'packages/core': run(['core adds']),
          },
        );

        expect(r.data['checks'], containsPair('test', false));
        expect(r.data['failing_packages'], contains('packages/core'));
        expect(r.data.containsKey('failing_at_base'), isFalse);
      },
    );

    test('without atBase nothing runs at base (A26)', () async {
      g.shell.failing['packages/core'] = ['core adds'];

      final r = await gate();

      expect(r.data['checks'], containsPair('test', false));
      expect(r.data['failing_packages'], {
        'packages/core': ['core adds'],
      });
      expect(r.data.containsKey('failing_at_base'), isFalse);
    });
  });

  group('tool/agentctl', () {
    test('the chain gate runs analyze and the full dart test in tool/agentctl '
        'when the chain changed it (A21)', () async {
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');

      final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

      expect(r.ok, isTrue, reason: r.summary);
      expect(g.shell.analyzed, ['tool/agentctl']);
      expect(g.shell.dartTests.map((c) => c.package), ['tool/agentctl']);
      final call = g.shell.dartTests.single;
      expect(call.args, [
        'test',
        '--reporter',
        'json',
        '--concurrency=2',
        '--coverage-path=coverage/lcov.info',
      ]);
      expect(call.env, {'CI': 'false'});
      expect(r.data['packages_run'], 5);
      expect(
        g.shell.others.where((c) => c.$1 == 'dart' && c.$2.first == 'analyze'),
        isEmpty,
      );
    });

    String lcovHit(int hit) {
      final lines = [
        for (var i = 1; i <= 1000; i++) 'DA:$i,${i <= hit ? 1 : 0}',
      ];
      return 'SF:lib/a.dart\n${lines.join('\n')}\nend_of_record\n';
    }

    Future<GateResult> agentctlGate(int hit, {double? floor}) {
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
      g.shell.lcov['tool/agentctl'] = lcovHit(hit);
      return workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        coverageFloor: floor,
      );
    }

    Map<Object?, Object?> checksOf(GateResult r) =>
        r.data['checks'] as Map<Object?, Object?>;

    test('the agentctl suite runs with --coverage-path and the green summary '
        'ends with its coverage and the floor (A5)', () async {
      final r = await agentctlGate(883, floor: 88.7);

      expect(r.ok, isTrue, reason: r.summary);
      expect(
        g.shell.dartTests.single.args,
        contains('--coverage-path=coverage/lcov.info'),
      );
      expect(r.summary, endsWith('agentctl coverage 88.3% (floor 88.7%)'));
      expect(
        r.data['agentctl_coverage'],
        '88.3% (883/1000 lines), floor 88.7%',
      );
    });

    test('coverage at the floor minus 0.5 passes and below it fails '
        'agentctl_coverage, naming hit, executable and floor (A5)', () async {
      final r = await agentctlGate(882, floor: 88.7);
      expect(r.ok, isTrue, reason: r.summary);
      expect(checksOf(r)['agentctl_coverage'], isTrue);

      final low = await agentctlGate(881, floor: 88.7);
      expect(low.ok, isFalse);
      expect(low.summary, 'failed: agentctl_coverage');
      expect(
        low.data['agentctl_coverage'],
        '88.1% (881/1000 lines), floor 88.7%',
      );
    });

    test('without a floor the agentctl coverage is reported and never fails '
        'the gate (A6)', () async {
      final r = await agentctlGate(500);

      expect(r.ok, isTrue, reason: r.summary);
      expect(r.summary, endsWith('agentctl coverage 50.0%'));
      expect(r.data['agentctl_coverage'], '50.0% (500/1000 lines)');
      expect(checksOf(r).containsKey('agentctl_coverage'), isFalse);
    });

    test('a cached agentctl pass reports the coverage it stored, and one '
        'without a stored lcov runs the suite again (A7)', () async {
      final cacheDir = Directory.systemTemp.createTempSync('gate_cache_');
      addTearDown(() => cacheDir.deleteSync(recursive: true));
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
      g.shell.lcov['tool/agentctl'] = lcovHit(883);
      Future<GateResult> gate() => workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        cache: GateCache(cacheDir.path, '01', files: g.ws.files),
        coverageFloor: 88.7,
      );

      await gate();
      expect(g.shell.dartTests, hasLength(1));
      final second = await gate();
      expect(g.shell.dartTests, hasLength(1));
      expect(second.data['cached'], contains('tool/agentctl'));
      expect(second.summary, endsWith('agentctl coverage 88.3% (floor 88.7%)'));

      final stored = cacheDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('tool_agentctl.lcov'));
      expect(stored, hasLength(1));
      stored.single.deleteSync();
      await gate();
      expect(g.shell.dartTests, hasLength(2));
    });

    test('a red agentctl suite is judged on its tests, with no '
        'agentctl_coverage check (A5)', () async {
      g.shell.failing['tool/agentctl'] = ['agentctl adds'];
      final r = await agentctlGate(883, floor: 88.7);

      expect(r.ok, isFalse);
      expect(r.summary, contains('test'));
      expect(checksOf(r).containsKey('agentctl_coverage'), isFalse);
      expect(r.data.containsKey('agentctl_coverage'), isFalse);
    });

    test('a chain that did not change tool/agentctl reports no agentctl '
        'coverage (A7)', () async {
      g.write('packages/demo/lib/demo.dart', _demo);
      g.shell.lcov['packages/demo'] = _demoLcov;

      final r = await workspaceGate(
        g.ws,
        gitFor(g.ws),
        'chain-gate',
        base,
        coverageFloor: 88.7,
      );

      expect(r.data.containsKey('agentctl_coverage'), isFalse);
      expect(r.summary, isNot(contains('agentctl coverage')));
    });

    test('the chain gate skips tool/agentctl when the chain did not change '
        'it (A21)', () async {
      g.write('packages/demo/lib/demo.dart', _demo);
      g.shell.lcov['packages/demo'] = _demoLcov;

      await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

      expect(g.shell.analyzed, isEmpty);
      expect(g.shell.dartTests, isEmpty);
    });

    test('an agentctl failure under the flag is reported under its package '
        'for the fixer (A21)', () async {
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');
      g.shell.failing['tool/agentctl'] = ['agentctl adds'];

      final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

      expect(r.ok, isFalse);
      expect(r.data['checks'], containsPair('test', false));
      expect(r.data['failing_packages'], {
        'tool/agentctl': ['agentctl adds'],
      });

      g.shell.failing.clear();
      g.shell.analyzeFails.add('tool/agentctl');
      final lint = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

      expect(lint.ok, isFalse);
      expect(lint.data['failing_packages'], {'tool/agentctl': <String>[]});
      expect(
        g.shell.dartTests,
        hasLength(1),
        reason: 'no test run after a lint',
      );
      expect(lint.details['test'], contains('dart analyze --fatal-infos'));
    });

    test('an agentctl failure without the flag halts the chain (A21)', () {
      const failing = {
        'tool/agentctl': ['agentctl adds'],
        'packages/core': ['core adds'],
      };

      expect(humanOnlyFailures(failing, selfHosting: false), ['tool/agentctl']);
      expect(humanOnlyFailures(failing, selfHosting: true), isEmpty);
      expect(
        humanOnlyFailures({'packages/core': <String>[]}, selfHosting: false),
        isEmpty,
      );
      expect(humanOnlyFailures(null, selfHosting: false), isEmpty);
    });
  });
}
