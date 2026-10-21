import '../../core/failure_bridge.dart';
import '../../result.dart';
import '../../spec.dart';
import '../../workspace.dart';
import '../../workspace/domain/repositories/config_files.dart';
import '../domain/plan_rules.dart';

GateResult planCheck(
  Workspace ws,
  String topic, {
  required ConfigFiles configFiles,
}) {
  final plan = Plan.load(ws, topic);
  final config = configFiles.at(ws.abs('tool/agentctl/config.yaml'));
  final issues = planIssues(
    ws,
    plan,
    budgets: config.budgets().orThrow(),
    config: config,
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
