import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/core/failure.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/plan/domain/lessons/lesson_rules.dart';
import 'package:agentctl/src/plan/domain/lessons/oversized_step_rule.dart';
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:fpdart/fpdart.dart';

Future<GateResult> planCheck(
  Workspace ws,
  GitRepositoryInterface git,
  String topic, {
  required ConfigFiles configFiles,
}) async {
  final Plan plan = Plan.load(ws, topic);
  final ConfigRepositoryInterface config = configFiles.at(
    ws.abs(HostProfile.current.agentctlPath('config.yaml')),
  );
  final Set<String> done = await _doneSteps(git, topic);
  final Budgets budgets = config.budgets().orThrow();
  final List<String> issues = await planIssuesAtBase(
    ws,
    plan,
    budgets: budgets,
    config: config,
    git: git,
    done: done,
  );
  final List<String> warnings = <String>[
    ...lessonWarnings(
      ws,
      plan,
      done: done,
      atBase: await symbolsAtBase(ws, plan, git: git, done: done),
    ),
    ...oversizedStepWarnings(plan, budgets, done: done),
  ];
  final int steps = plan.chains.fold(0, (int n, Chain c) => n + c.steps.length);
  return GateResult(
    'plan-check',
    ok: issues.isEmpty,
    summary: issues.isEmpty
        ? '${plan.chains.length} chains, $steps steps — plan is well-formed'
        : '${issues.length} problem(s) in the plan',
    data: <String, Object?>{
      'issues': issues,
      if (warnings.isNotEmpty) 'warnings': warnings,
    },
  );
}

Future<Set<String>> _doneSteps(GitRepositoryInterface git, String topic) async {
  final Either<Failure, List<TrailerCommit>> log = await git.commitsOn('HEAD');
  return log.fold(
    (_) => const <String>{},
    (List<TrailerCommit> commits) => <String>{
      for (final TrailerCommit c in commits)
        if (c.topic == topic && (c.step ?? '').isNotEmpty) c.step!,
    },
  );
}
