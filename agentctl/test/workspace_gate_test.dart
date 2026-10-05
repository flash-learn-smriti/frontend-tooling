import 'package:agentctl/src/commands/orchestrator_gates.dart';
import 'package:test/test.dart';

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
    await workspaceGate(g.ws, 'chain-gate', base);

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

    await workspaceGate(g.ws, 'chain-gate', base);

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

    final r = await workspaceGate(g.ws, 'chain-gate', base);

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

    final r = await workspaceGate(g.ws, 'chain-gate', base);

    expect(r.data['diff_coverage'], '75% (3/4 lines)');
    expect(r.data['checks'], containsPair('coverage', false));
    expect(r.data['uncovered'], ['packages/demo/lib/demo.dart: 3']);
  });

  test('a touched package whose tests fail is a coverage failure', () async {
    g.write('packages/demo/lib/demo.dart', _demo);
    g.shell.failing['packages/demo'] = ['demo works'];

    final r = await workspaceGate(g.ws, 'chain-gate', base);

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

    final r = await workspaceGate(g.ws, 'chain-gate', base);

    expect(r.ok, isTrue, reason: r.summary);
    expect(r.summary, contains('100%'));
    expect(r.data['packages_run'], 4);
  });
}
