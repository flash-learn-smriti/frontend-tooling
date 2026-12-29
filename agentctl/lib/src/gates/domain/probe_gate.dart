import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/fallback_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/probe_verdict.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';

const Set<String> _probeSkippedTdd = <String>{'characterize', 'none'};

Future<GateResult> probeRed(StepContext ctx) async {
  final Step step = ctx.step;
  if (_probeSkippedTdd.contains(step.tdd)) {
    return GateResult(
      'probe',
      ok: true,
      summary: 'tdd: ${step.tdd} — probe skipped',
      data: <String, Object?>{'wrong_reason': <Map<String, String>>[]},
    );
  }

  final List<Map<String, String>> wrongReason = <Map<String, String>>[];
  for (final MapEntry<String, List<String>>(
        key: String dir,
        value: List<String> files,
      )
      in ctx.testsByPackage().entries) {
    final TestRun run;
    try {
      run = await runFlutterTests(ctx.ws, dir, files);
    } on DisplayUnavailable catch (e) {
      return _displayUnavailable(e);
    }
    if (run.compiled) {
      wrongReason.addAll(_setupFailures(step, dir, run));
    }
  }

  for (final FallbackGap g in await stepFallbackGaps(ctx)) {
    wrongReason.add(_fallbackFinding(g));
  }

  return _probeResult(wrongReason);
}

GateResult _displayUnavailable(DisplayUnavailable e) => GateResult(
  'probe',
  ok: false,
  summary: 'display unavailable: ${e.reason}',
  data: <String, Object?>{
    'display_unavailable': <String>[e.reason],
  },
);

List<Map<String, String>> _setupFailures(Step step, String dir, TestRun run) =>
    <Map<String, String>>[
      for (final TestSpec spec in step.tests.where(
        (TestSpec t) => t.file.startsWith('$dir/'),
      ))
        for (final String c in spec.cases) ?_caseFailure(run, dir, spec, c),
    ];

Map<String, String>? _caseFailure(
  TestRun run,
  String dir,
  TestSpec spec,
  String c,
) {
  final List<TestOutcome> failing = run
      .hits(spec.file, dir, c)
      .where((TestOutcome t) => !t.passed)
      .toList();
  if (failing.isEmpty) {
    return null;
  }
  return probeWrongReason('${spec.file}: "$c"', failing);
}

Map<String, String> _fallbackFinding(FallbackGap g) => <String, String>{
  'case': '${g.file}:${g.line}',
  'kind': 'fallback',
  'error': 'no registerFallbackValue for ${g.type}',
  'hint': g.hint,
};

GateResult _probeResult(List<Map<String, String>> wrongReason) => GateResult(
  'probe',
  ok: wrongReason.isEmpty,
  summary: wrongReason.isEmpty
      ? 'no planned case fails on test setup — probe passes'
      : '${wrongReason.length} case(s) fail on test setup, not on the '
            'behaviour: ${wrongReason.map(_describe).join('; ')}',
  data: <String, Object?>{'wrong_reason': wrongReason},
);

String _describe(Map<String, String> w) =>
    '${w['case']} — ${w['error']} (hint: ${w['hint']})';
