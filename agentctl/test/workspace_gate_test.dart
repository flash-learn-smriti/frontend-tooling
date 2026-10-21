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

  group('tool/agentctl', () {
    test('the chain gate runs analyze and the full dart test in tool/agentctl '
        'when the chain changed it (A21)', () async {
      g.write('tool/agentctl/lib/a.dart', 'int a() => 1;\n');

      final r = await workspaceGate(g.ws, gitFor(g.ws), 'chain-gate', base);

      expect(r.ok, isTrue, reason: r.summary);
      expect(g.shell.analyzed, ['tool/agentctl']);
      expect(g.shell.dartTests.map((c) => c.package), ['tool/agentctl']);
      final call = g.shell.dartTests.single;
      expect(call.args, ['test', '--reporter', 'json']);
      expect(call.env, {'CI': 'false'});
      expect(r.data['packages_run'], 5);
      expect(
        g.shell.others.where((c) => c.$1 == 'dart' && c.$2.first == 'analyze'),
        isEmpty,
      );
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
