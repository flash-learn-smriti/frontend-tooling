import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/repositories/config_files.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/workspace.dart';
import '../domain/plan_rules.dart';
import '../domain/spec.dart';

Future<GateResult> planCheck(
  Workspace ws,
  GitRepositoryInterface git,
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
    git: git,
    done: await _doneSteps(git, topic),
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
Future<Set<String>> _doneSteps(GitRepositoryInterface git, String topic) async {
  final log = await git.commitsOn('HEAD');
  return log.fold(
    (_) => const {},
    (commits) => {
      for (final c in commits)
        if (c.topic == topic && (c.step ?? '').isNotEmpty) c.step!,
    },
  );
}
