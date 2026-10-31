import '../../core/failure_bridge.dart';
import '../../orchestrator/trailers.dart';
import '../../result.dart';
import '../../spec.dart';
import '../../workspace.dart';
import '../../workspace/domain/repositories/config_files.dart';
import '../domain/plan_rules.dart';

Future<GateResult> planCheck(
  Workspace ws,
  String topic, {
  required ConfigFiles configFiles,
}) async {
  final plan = Plan.load(ws, topic);
  final config = configFiles.at(ws.abs('tool/agentctl/config.yaml'));
  final issues = await planIssuesAtBase(
    ws,
    plan,
    budgets: config.budgets().orThrow(),
    config: config,
    done: await _doneSteps(ws, topic),
  );
  final steps = plan.chains.fold(0, (n, c) => n + c.steps.length);
  return GateResult(
    'plan-check',
    ok: issues.isEmpty,
    summary: issues.isEmpty
        ? '${plan.chains.length} chains, $steps steps — plan is well-formed'
        : '${issues.length} problem(s) in the plan',
    data: {'issues': issues},
  );
}

/// Steps of [topic] with a commit on HEAD: they already ran, so later steps
/// may have grown the files they measure.
Future<Set<String>> _doneSteps(Workspace ws, String topic) async {
  final log = await ws.git(['log', '--format=%H%x1f%s%x1f%B%x1e', 'HEAD']);
  if (log.exitCode != 0) return const {};
  return {
    for (final c in parseLog(log.stdout))
      if (c.topic == topic && (c.step ?? '').isNotEmpty) c.step!,
  };
}
