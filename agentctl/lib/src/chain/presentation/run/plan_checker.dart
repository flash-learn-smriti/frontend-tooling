import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/presentation/run/run_access.dart';
import 'package:agentctl/src/plan/domain/plan_rules.dart';
import 'package:agentctl/src/plan/domain/spec.dart';
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/trailers.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:injectable/injectable.dart';

/// Steps already run: every step of a chain below [chainNumber], and every
/// non-empty step id of [commits].
Set<String> doneSteps(
  Plan plan,
  int chainNumber,
  Iterable<TrailerCommit> commits,
) => {
  for (final c in plan.chains)
    if (c.number < chainNumber) ...c.steps.map((s) => s.id),
  for (final c in commits)
    if ((c.step ?? '').isNotEmpty) c.step!,
};

/// The plan-check of the spec as it is on disk, in-process.
@LazySingleton(scope: 'run')
class PlanChecker with RunAccess {
  PlanChecker({
    required this.ctx,
    required this.store,
    required this.ws,
    required this.configFiles,
    required this.git,
  });

  @override
  final RunContext ctx;
  @override
  final RunStateStore store;
  final Workspace ws;
  final ConfigFiles configFiles;
  final GitRepositoryInterface git;

  /// plan-check of the spec as it is on disk now.
  Future<List<String>> issues() {
    final plan = Plan.load(ws, topic);
    return planIssuesAtBase(
      ws,
      plan,
      git: git,
      budgets: budgets,
      config: configFiles.at(ws.abs('tool/agentctl/config.yaml')),
      done: doneSteps(plan, chainNumber, commits),
    );
  }
}
