import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/fallback_coverage.dart';
import 'package:agentctl/src/gates/domain/flutter_tests.dart';
import 'package:agentctl/src/gates/domain/probe_verdict.dart';
import 'package:agentctl/src/gates/domain/step_context.dart';
import 'package:agentctl/src/plan/domain/entities/step.dart';
import 'package:agentctl/src/workspace/domain/virtual_display.dart';

Future<GateResult> probeRed(StepContext ctx) async {
  final Step step = ctx.step;
  if (step.tdd == 'characterize' || step.tdd == 'none') {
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
      return GateResult(
        'probe',
        ok: false,
        summary: 'display unavailable: ${e.reason}',
        data: <String, Object?>{
          'display_unavailable': <String>[e.reason],
        },
      );
    }
    if (!run.compiled) {
      continue;
    }
    for (final TestSpec spec in step.tests.where(
      (TestSpec t) => t.file.startsWith('$dir/'),
    )) {
      for (final String c in spec.cases) {
        final List<TestOutcome> failing = run
            .hits(spec.file, dir, c)
            .where((TestOutcome t) => !t.passed)
            .toList();
        if (failing.isEmpty) {
          continue;
        }
        final Map<String, String>? verdict = probeWrongReason(
          '${spec.file}: "$c"',
          failing,
        );
        if (verdict != null) {
          wrongReason.add(verdict);
        }
      }
    }
  }

  for (final FallbackGap g in await stepFallbackGaps(ctx)) {
    wrongReason.add(<String, String>{
      'case': '${g.file}:${g.line}',
      'kind': 'fallback',
      'error': 'no registerFallbackValue for ${g.type}',
      'hint': g.hint,
    });
  }

  return GateResult(
    'probe',
    ok: wrongReason.isEmpty,
    summary: wrongReason.isEmpty
        ? 'no planned case fails on test setup — probe passes'
        : '${wrongReason.length} case(s) fail on test setup, not on the '
              'behaviour: ${wrongReason.map(_describe).join('; ')}',
    data: <String, Object?>{'wrong_reason': wrongReason},
  );
}

String _describe(Map<String, String> w) =>
    '${w['case']} — ${w['error']} (hint: ${w['hint']})';
