import '../flutter_tests.dart';
import '../result.dart';
import '../shell.dart';
import '../workspace.dart';
import 'coverage.dart';

/// The end-of-chain gate: whole-workspace tests, lint, format, coverage.
Future<GateResult> chainGate(Workspace ws, String topic, String chain) async {
  final checks = <String, bool>{};
  final details = <String, Object?>{};

  Future<void> check(String name, Future<ProcResult> run) async {
    final r = await run;
    checks[name] = r.ok;
    if (!r.ok) details[name] = tail(r.output, name == 'test' ? 120 : 60);
  }

  await check('test', ws.runWithEnv('just', ['test'], env: gateTestEnv));
  await check('lint', ws.run('just', ['lint']));
  await check(
    'format',
    ws.run('dart', ['format', '--output=none', '--set-exit-if-changed', '.']),
  );

  final cov = await coverage(ws, topic, chain);
  checks['coverage'] = cov.ok;
  if (!cov.ok) details['coverage'] = {...cov.data, ...cov.details};

  final failed = [
    for (final e in checks.entries)
      if (!e.value) e.key,
  ];
  return GateResult(
    'chain',
    ok: failed.isEmpty,
    summary: failed.isEmpty
        ? 'chain $chain green: test, lint, format, coverage'
        : 'failed: ${failed.join(', ')}',
    data: {'checks': checks, if (!cov.ok) 'coverage_below': cov.data['below']},
    details: details,
  );
}
