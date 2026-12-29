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

// quality-ignore: parameter-count — the scope entry point registers independent injected collaborators, one GetIt binding each, so no parameter belongs with another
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
  final RunStateStore store = RunStateStore(initial);
  getIt
    ..registerSingleton<RunContext>(ctx)
    ..registerSingleton<RunStateStore>(store)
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
        store: store,
        phases: getIt.getAll<Phase>().toList(),
      ),
    );
}
