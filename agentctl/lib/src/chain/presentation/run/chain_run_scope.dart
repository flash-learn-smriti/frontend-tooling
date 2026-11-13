import 'package:agentctl/src/agents/domain/agent_runner.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/phase.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:get_it/get_it.dart';

/// Registers what a chain run is built from in the current (run) scope: the
/// context, the state store, the hand-built adapters and the [StepPipeline]
/// over every registered [Phase].
void pushChainRunScope(
  GetIt getIt, {
  required RunContext ctx,
  required RunState initial,
  required GitRepositoryInterface git,
  required GitHubRepositoryInterface github,
  required Repo repo,
  required AgentRunner runner,
  required Gates gates,
  required SandboxLauncher launcher,
  required StatusFile status,
  required Clock clock,
}) {
  getIt
    ..registerSingleton<RunContext>(ctx)
    ..registerSingleton<RunStateStore>(RunStateStore(initial))
    ..registerSingleton<GitRepositoryInterface>(git)
    ..registerSingleton<GitHubRepositoryInterface>(github)
    ..registerSingleton<Repo>(repo)
    ..registerSingleton<AgentRunner>(runner)
    ..registerSingleton<Gates>(gates)
    ..registerSingleton<SandboxLauncher>(launcher)
    ..registerSingleton<StatusFile>(status)
    ..registerSingleton<Clock>(clock)
    ..registerLazySingleton<StepPipeline>(
      () => StepPipeline(
        ctx: ctx,
        store: getIt<RunStateStore>(),
        phases: getIt.getAll<Phase>().toList(),
      ),
    );
}
