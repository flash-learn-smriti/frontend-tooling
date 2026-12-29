// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'package:agentctl/src/agents/domain/agent_runner.dart' as _i286;
import 'package:agentctl/src/agents/presentation/commands/probe_context_command.dart'
    as _i380;
import 'package:agentctl/src/agents/presentation/commands/sandbox_settings_command.dart'
    as _i820;
import 'package:agentctl/src/chain/domain/entities/run_context.dart' as _i1027;
import 'package:agentctl/src/chain/domain/entities/run_state.dart' as _i38;
import 'package:agentctl/src/chain/domain/ledger.dart' as _i496;
import 'package:agentctl/src/chain/domain/phase.dart' as _i35;
import 'package:agentctl/src/chain/domain/state_paths.dart' as _i574;
import 'package:agentctl/src/chain/domain/status_file.dart' as _i323;
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart'
    as _i56;
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart' as _i159;
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart'
    as _i589;
import 'package:agentctl/src/chain/presentation/agents/ladder.dart' as _i321;
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart'
    as _i305;
import 'package:agentctl/src/chain/presentation/agents/lessons.dart' as _i62;
import 'package:agentctl/src/chain/presentation/agents/plan_amender.dart'
    as _i457;
import 'package:agentctl/src/chain/presentation/chain_run.dart' as _i1007;
import 'package:agentctl/src/chain/presentation/commands/run_chain_command.dart'
    as _i180;
import 'package:agentctl/src/chain/presentation/commands/step_deps_command.dart'
    as _i788;
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart' as _i284;
import 'package:agentctl/src/chain/presentation/gates/clone_stage.dart'
    as _i636;
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart'
    as _i343;
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart'
    as _i230;
import 'package:agentctl/src/chain/presentation/phases/deps_phase.dart'
    as _i443;
import 'package:agentctl/src/chain/presentation/phases/gate_disputes.dart'
    as _i75;
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart'
    as _i524;
import 'package:agentctl/src/chain/presentation/phases/mutation_phase.dart'
    as _i197;
import 'package:agentctl/src/chain/presentation/phases/mutation_survivors_impl.dart'
    as _i893;
import 'package:agentctl/src/chain/presentation/phases/polish_phase.dart'
    as _i1055;
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart'
    as _i1058;
import 'package:agentctl/src/chain/presentation/phases/red_probe.dart' as _i53;
import 'package:agentctl/src/chain/presentation/phases/snap_phase.dart'
    as _i328;
import 'package:agentctl/src/chain/presentation/phases/spec_disputes.dart'
    as _i377;
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart'
    as _i64;
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart'
    as _i803;
import 'package:agentctl/src/chain/presentation/report/spec_issues.dart'
    as _i50;
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart'
    as _i1068;
import 'package:agentctl/src/chain/presentation/review/review_diffs.dart'
    as _i613;
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart'
    as _i875;
import 'package:agentctl/src/chain/presentation/review/review_poster.dart'
    as _i57;
import 'package:agentctl/src/chain/presentation/review/skeptic.dart' as _i904;
import 'package:agentctl/src/chain/presentation/run/committer.dart' as _i88;
import 'package:agentctl/src/chain/presentation/run/dependencies.dart' as _i81;
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart'
    as _i103;
import 'package:agentctl/src/chain/presentation/run/mutation_notes.dart'
    as _i255;
import 'package:agentctl/src/chain/presentation/run/plan_checker.dart' as _i214;
import 'package:agentctl/src/chain/presentation/run/preflight.dart' as _i685;
import 'package:agentctl/src/chain/presentation/run/run_records.dart' as _i1024;
import 'package:agentctl/src/chain/presentation/run/run_support.dart' as _i265;
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart' as _i378;
import 'package:agentctl/src/core/cli/agentctl_command.dart' as _i134;
import 'package:agentctl/src/core/provide.dart' as _i503;
import 'package:agentctl/src/feature/domain/local_env.dart' as _i235;
import 'package:agentctl/src/feature/presentation/commands/feature_finish_command.dart'
    as _i646;
import 'package:agentctl/src/feature/presentation/commands/feature_run_command.dart'
    as _i1039;
import 'package:agentctl/src/feature/presentation/commands/feature_start_command.dart'
    as _i570;
import 'package:agentctl/src/feature/presentation/commands/gh_sync_command.dart'
    as _i941;
import 'package:agentctl/src/feature/presentation/commands/publish_milestone_command.dart'
    as _i102;
import 'package:agentctl/src/feature/presentation/commands/publish_plan_command.dart'
    as _i1041;
import 'package:agentctl/src/feature/presentation/commands/restack_command.dart'
    as _i205;
import 'package:agentctl/src/feature/presentation/commands/rollback_command.dart'
    as _i932;
import 'package:agentctl/src/gates/data/archive_base_tests.dart' as _i980;
import 'package:agentctl/src/gates/data/package_mutation_gate.dart' as _i90;
import 'package:agentctl/src/gates/data/run_sh_launcher.dart' as _i653;
import 'package:agentctl/src/gates/domain/base_tests.dart' as _i500;
import 'package:agentctl/src/gates/domain/gates.dart' as _i763;
import 'package:agentctl/src/gates/domain/mutation_gate.dart' as _i824;
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart' as _i768;
import 'package:agentctl/src/gates/presentation/commands/bench_command.dart'
    as _i476;
import 'package:agentctl/src/gates/presentation/commands/chain_gate_command.dart'
    as _i804;
import 'package:agentctl/src/gates/presentation/commands/chain_lint_command.dart'
    as _i725;
import 'package:agentctl/src/gates/presentation/commands/chain_tests_command.dart'
    as _i834;
import 'package:agentctl/src/gates/presentation/commands/check_command.dart'
    as _i318;
import 'package:agentctl/src/gates/presentation/commands/coverage_command.dart'
    as _i597;
import 'package:agentctl/src/gates/presentation/commands/deps_command.dart'
    as _i466;
import 'package:agentctl/src/gates/presentation/commands/docs_check_command.dart'
    as _i892;
import 'package:agentctl/src/gates/presentation/commands/gen_command.dart'
    as _i640;
import 'package:agentctl/src/gates/presentation/commands/green_command.dart'
    as _i1057;
import 'package:agentctl/src/gates/presentation/commands/motion_check_command.dart'
    as _i930;
import 'package:agentctl/src/gates/presentation/commands/platform_builds_command.dart'
    as _i283;
import 'package:agentctl/src/gates/presentation/commands/polish_command.dart'
    as _i963;
import 'package:agentctl/src/gates/presentation/commands/precheck_command.dart'
    as _i845;
import 'package:agentctl/src/gates/presentation/commands/quick_command.dart'
    as _i1005;
import 'package:agentctl/src/gates/presentation/commands/red_command.dart'
    as _i17;
import 'package:agentctl/src/gates/presentation/commands/remote_tests_command.dart'
    as _i961;
import 'package:agentctl/src/gates/presentation/commands/route_walk_command.dart'
    as _i65;
import 'package:agentctl/src/gates/presentation/commands/snap_command.dart'
    as _i528;
import 'package:agentctl/src/gates/presentation/commands/test_files_command.dart'
    as _i391;
import 'package:agentctl/src/github/data/repositories/github_repository.dart'
    as _i558;
import 'package:agentctl/src/github/domain/repositories/board_for.dart'
    as _i962;
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart'
    as _i983;
import 'package:agentctl/src/plan/presentation/commands/migrate_notes_command.dart'
    as _i31;
import 'package:agentctl/src/plan/presentation/commands/new_spec_command.dart'
    as _i942;
import 'package:agentctl/src/plan/presentation/commands/plan_check_command.dart'
    as _i200;
import 'package:agentctl/src/plan/presentation/commands/progress_command.dart'
    as _i19;
import 'package:agentctl/src/reporting/presentation/commands/estimates_command.dart'
    as _i493;
import 'package:agentctl/src/reporting/presentation/commands/status_command.dart'
    as _i920;
import 'package:agentctl/src/workspace/data/cp_tree_copier.dart' as _i132;
import 'package:agentctl/src/workspace/data/io/io_file_store.dart' as _i910;
import 'package:agentctl/src/workspace/data/io/io_host_environment.dart'
    as _i532;
import 'package:agentctl/src/workspace/data/io/io_lock_store.dart' as _i538;
import 'package:agentctl/src/workspace/data/io/io_process_control.dart'
    as _i224;
import 'package:agentctl/src/workspace/data/io/system_clock.dart' as _i135;
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart'
    as _i909;
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart'
    as _i777;
import 'package:agentctl/src/workspace/domain/clock.dart' as _i1015;
import 'package:agentctl/src/workspace/domain/file_store.dart' as _i117;
import 'package:agentctl/src/workspace/domain/host_environment.dart' as _i979;
import 'package:agentctl/src/workspace/domain/lock_store.dart' as _i967;
import 'package:agentctl/src/workspace/domain/process_control.dart' as _i611;
import 'package:agentctl/src/workspace/domain/repo.dart' as _i456;
import 'package:agentctl/src/workspace/domain/repositories/config_files.dart'
    as _i609;
import 'package:agentctl/src/workspace/domain/repositories/config_repository_interface.dart'
    as _i1047;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart'
    as _i811;
import 'package:agentctl/src/workspace/domain/retry.dart' as _i149;
import 'package:agentctl/src/workspace/domain/shell.dart' as _i342;
import 'package:agentctl/src/workspace/domain/tree_copier.dart' as _i118;
import 'package:agentctl/src/workspace/domain/trusted_root.dart' as _i554;
import 'package:agentctl/src/workspace/domain/workspace.dart' as _i521;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  _i174.GetIt init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) {
    this.enableRegisteringMultipleInstancesOfOneType();
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    gh.factory<_i134.AgentctlCommand>(
      () => _i640.GenCommand(workspaceOf: gh<_i503.Provide<_i521.Workspace>>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i528.SnapCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i725.ChainLintCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.lazySingleton<_i979.HostEnvironment>(
      () => const _i532.IoHostEnvironment(),
    );
    gh.factory<_i768.SandboxLauncher>(
      () => _i653.RunShLauncher(gh<_i342.Shell>(), gh<_i574.StatePaths>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i1039.FeatureRunCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        host: gh<_i979.HostEnvironment>(),
      ),
    );
    gh.lazySingleton<_i967.LockStore>(() => const _i538.IoLockStore());
    gh.factory<_i134.AgentctlCommand>(
      () => _i180.RunChainCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        host: gh<_i979.HostEnvironment>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i930.MotionCheckCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i1005.QuickCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i963.PolishCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i834.ChainTestsCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i17.RedCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i811.GitRepositoryInterface>(
      () => _i909.GitRepository(gh<_i521.Workspace>(), gh<_i149.InfraRetry>()),
    );
    gh.factory<_i983.GitHubRepositoryInterface>(
      () =>
          _i558.GitHubRepository(gh<_i521.Workspace>(), gh<_i149.InfraRetry>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i391.TestFilesCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i597.CoverageCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i892.DocsCheckCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i102.PublishMilestoneCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        repoForOf: gh<_i235.RepoForProvider>(),
      ),
    );
    gh.lazySingleton<_i1015.Clock>(() => const _i135.SystemClock());
    gh.factory<_i134.AgentctlCommand>(
      () => _i646.FeatureFinishCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        host: gh<_i979.HostEnvironment>(),
        locks: gh<_i967.LockStore>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.lazySingleton<_i117.FileStore>(() => const _i910.IoFileStore());
    gh.lazySingleton<_i609.ConfigFiles>(
      () => _i777.IoConfigFiles(gh<_i117.FileStore>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () =>
          _i476.BenchCommand(workspaceOf: gh<_i503.Provide<_i521.Workspace>>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i788.StepDepsCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        host: gh<_i979.HostEnvironment>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i500.BaseTests>(() => _i980.ArchiveBaseTests());
    gh.lazySingleton<_i118.TreeCopier>(
      () => _i132.CpTreeCopier(gh<_i342.Shell>(), gh<_i117.FileStore>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i961.RemoteTestsCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i941.GhSyncCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        trustedRootOf: gh<_i503.Provide<_i554.TrustedRoot>>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i31.MigrateNotesCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        configFiles: gh<_i609.ConfigFiles>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i804.ChainGateCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        host: gh<_i979.HostEnvironment>(),
        baseTests: gh<_i500.BaseTests>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i942.NewSpecCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i493.EstimatesCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
      ),
    );
    gh.lazySingleton<_i611.ProcessControl>(
      () => _i224.IoProcessControl(gh<_i1015.Clock>()),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i19.ProgressCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i283.PlatformBuildsCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i932.RollbackCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        host: gh<_i979.HostEnvironment>(),
        locks: gh<_i967.LockStore>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i65.RouteWalkCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i845.PrecheckCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        configFiles: gh<_i609.ConfigFiles>(),
        host: gh<_i979.HostEnvironment>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i570.FeatureStartCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        host: gh<_i979.HostEnvironment>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i1041.PublishPlanCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        trustedRootOf: gh<_i503.Provide<_i554.TrustedRoot>>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        clock: gh<_i1015.Clock>(),
        configFiles: gh<_i609.ConfigFiles>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i1057.GreenCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        configFiles: gh<_i609.ConfigFiles>(),
        host: gh<_i979.HostEnvironment>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i205.RestackCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        configOf: gh<_i503.Provide<_i1047.ConfigRepositoryInterface>>(),
        gitHubOf: gh<_i503.Provide<_i983.GitHubRepositoryInterface>>(),
        boardForOf: gh<_i962.BoardForProvider>(),
        repoForOf: gh<_i235.RepoForProvider>(),
        host: gh<_i979.HostEnvironment>(),
        locks: gh<_i967.LockStore>(),
        clock: gh<_i1015.Clock>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i200.PlanCheckCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        configFiles: gh<_i609.ConfigFiles>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i318.CheckCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
        configFiles: gh<_i609.ConfigFiles>(),
        host: gh<_i979.HostEnvironment>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i466.DepsCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        host: gh<_i979.HostEnvironment>(),
        clock: gh<_i1015.Clock>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i920.StatusCommand(
        host: gh<_i979.HostEnvironment>(),
        files: gh<_i117.FileStore>(),
        clock: gh<_i1015.Clock>(),
        control: gh<_i611.ProcessControl>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i820.SandboxSettingsCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        host: gh<_i979.HostEnvironment>(),
        control: gh<_i611.ProcessControl>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    gh.factory<_i134.AgentctlCommand>(
      () => _i380.ProbeContextCommand(
        workspaceOf: gh<_i503.Provide<_i521.Workspace>>(),
        runnerFor: gh<_i286.AgentRunnerFor>(),
        host: gh<_i979.HostEnvironment>(),
        files: gh<_i117.FileStore>(),
        control: gh<_i611.ProcessControl>(),
        configFiles: gh<_i609.ConfigFiles>(),
        gitOf: gh<_i503.Provide<_i811.GitRepositoryInterface>>(),
      ),
    );
    return this;
  }

  // initializes the registration of run-scope dependencies inside of GetIt
  _i174.GetIt initRunScope({_i174.ScopeDisposeFunc? dispose}) {
    return _i526.GetItHelper(this).initScope(
      'run',
      dispose: dispose,
      init: (_i526.GetItHelper gh) {
        final mutationGateModule = _$MutationGateModule();
        gh.lazySingleton<_i1024.RunRecords>(
          () => _i1024.RunRecords(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            clock: gh<_i1015.Clock>(),
          ),
        );
        gh.lazySingleton<_i197.ReviewerNotes>(
          () => _i255.MutationNotes(gh<_i38.RunStateStore>()),
        );
        gh.lazySingleton<_i824.MutationGate>(
          () => mutationGateModule.gate(
            gh<_i521.Workspace>(),
            gh<_i118.TreeCopier>(),
            gh<_i117.FileStore>(),
          ),
        );
        gh.lazySingleton<_i589.BudgetGuard>(
          () => _i589.BudgetGuard(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ledger: gh<_i496.Ledger>(),
          ),
        );
        gh.lazySingleton<_i265.RunSupport>(
          () => _i265.RunSupport(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            repo: gh<_i456.Repo>(),
            infra: gh<_i149.InfraRetry>(),
            status: gh<_i323.StatusFile>(),
            clock: gh<_i1015.Clock>(),
          ),
        );
        gh.lazySingleton<_i81.Dependencies>(
          () => _i81.Dependencies(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            infra: gh<_i149.InfraRetry>(),
            host: gh<_i979.HostEnvironment>(),
            git: gh<_i811.GitRepositoryInterface>(),
            clock: gh<_i1015.Clock>(),
          ),
        );
        gh.lazySingleton<_i53.RedProbe>(
          () => _i53.RedProbe(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            runnerFor: gh<_i286.AgentRunnerFor>(),
            ledger: gh<_i496.Ledger>(),
            git: gh<_i811.GitRepositoryInterface>(),
            host: gh<_i979.HostEnvironment>(),
            copier: gh<_i118.TreeCopier>(),
            control: gh<_i611.ProcessControl>(),
          ),
        );
        gh.lazySingleton<_i56.AgentLauncher>(
          () => _i56.AgentLauncher(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ledger: gh<_i496.Ledger>(),
            runner: gh<_i286.AgentRunner>(),
            status: gh<_i323.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
          ),
        );
        gh.lazySingleton<_i803.GitHubReporter>(
          () => _i803.GitHubReporter(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            repo: gh<_i456.Repo>(),
            ledger: gh<_i496.Ledger>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            status: gh<_i323.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            records: gh<_i1024.RunRecords>(),
          ),
        );
        gh.lazySingleton<_i214.PlanChecker>(
          () => _i214.PlanChecker(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            configFiles: gh<_i609.ConfigFiles>(),
            git: gh<_i811.GitRepositoryInterface>(),
          ),
        );
        gh.lazySingleton<_i88.Committer>(
          () => _i88.Committer(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            repo: gh<_i456.Repo>(),
            launcher: gh<_i768.SandboxLauncher>(),
          ),
        );
        gh.lazySingleton<_i893.StepLibDiff>(
          () => _i893.StepLibDiff.of(
            gh<_i811.GitRepositoryInterface>(),
            gh<_i1027.RunContext>(),
          ),
        );
        gh.lazySingleton<_i57.ReviewPoster>(
          () => _i57.ReviewPoster(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            repo: gh<_i456.Repo>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            support: gh<_i265.RunSupport>(),
          ),
        );
        gh.lazySingleton<_i103.HaltReporter>(
          () => _i103.HaltReporter(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            repo: gh<_i456.Repo>(),
            ledger: gh<_i496.Ledger>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            status: gh<_i323.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i685.Preflight>(
          () => _i685.Preflight(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            repo: gh<_i456.Repo>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            support: gh<_i265.RunSupport>(),
            committer: gh<_i88.Committer>(),
            dependencies: gh<_i81.Dependencies>(),
            reporter: gh<_i803.GitHubReporter>(),
            configFiles: gh<_i609.ConfigFiles>(),
          ),
        );
        gh.lazySingleton<_i50.SpecIssues>(
          () => _i50.SpecIssues(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            repo: gh<_i456.Repo>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i62.Lessons>(
          () => _i62.Lessons(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            ledger: gh<_i496.Ledger>(),
            repo: gh<_i456.Repo>(),
            agents: gh<_i56.AgentLauncher>(),
            records: gh<_i1024.RunRecords>(),
            support: gh<_i265.RunSupport>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i343.GateRunner>(
          () => _i343.GateRunner(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            ledger: gh<_i496.Ledger>(),
            gates: gh<_i763.Gates>(),
            status: gh<_i323.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            dependencies: gh<_i81.Dependencies>(),
            git: gh<_i811.GitRepositoryInterface>(),
          ),
        );
        gh.lazySingleton<_i378.WrapUp>(
          () => _i378.WrapUp(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            repo: gh<_i456.Repo>(),
            ledger: gh<_i496.Ledger>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            status: gh<_i323.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            agents: gh<_i56.AgentLauncher>(),
            committer: gh<_i88.Committer>(),
            support: gh<_i265.RunSupport>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i443.DepsPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            committer: gh<_i88.Committer>(),
            dependencies: gh<_i81.Dependencies>(),
            infra: gh<_i149.InfraRetry>(),
            host: gh<_i979.HostEnvironment>(),
          ),
        );
        gh.lazySingleton<_i613.ReviewDiffs>(
          () => _i613.ReviewDiffs(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            git: gh<_i811.GitRepositoryInterface>(),
            committer: gh<_i88.Committer>(),
          ),
        );
        gh.lazySingleton<_i197.MutationSurvivors>(
          () => _i893.GateMutationSurvivors(
            diff: gh<_i893.StepLibDiff>(),
            gate: gh<_i824.MutationGate>(),
          ),
        );
        gh.lazySingleton<_i904.Skeptic>(
          () => _i904.Skeptic(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            ledger: gh<_i496.Ledger>(),
            agents: gh<_i56.AgentLauncher>(),
            diffs: gh<_i613.ReviewDiffs>(),
            committer: gh<_i88.Committer>(),
          ),
        );
        gh.lazySingleton<_i457.PlanAmender>(
          () => _i457.PlanAmender(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            agents: gh<_i56.AgentLauncher>(),
            committer: gh<_i88.Committer>(),
            checker: gh<_i214.PlanChecker>(),
            dependencies: gh<_i81.Dependencies>(),
            infra: gh<_i149.InfraRetry>(),
            host: gh<_i979.HostEnvironment>(),
          ),
        );
        gh.lazySingleton<_i159.Arbiter>(
          () => _i159.Arbiter(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            git: gh<_i811.GitRepositoryInterface>(),
            agents: gh<_i56.AgentLauncher>(),
            gateRunner: gh<_i343.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i328.SnapPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            support: gh<_i265.RunSupport>(),
            committer: gh<_i88.Committer>(),
            gateRunner: gh<_i343.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i305.LadderAttempt>(
          () => _i305.LadderAttempt(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ledger: gh<_i496.Ledger>(),
            agents: gh<_i56.AgentLauncher>(),
            gateRunner: gh<_i343.GateRunner>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
          ),
        );
        gh.lazySingleton<_i321.Ladder>(
          () => _i321.Ladder(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ledger: gh<_i496.Ledger>(),
            attempts: gh<_i305.LadderAttempt>(),
            arbiter: gh<_i159.Arbiter>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
            agents: gh<_i56.AgentLauncher>(),
            gateRunner: gh<_i343.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i1055.PolishPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ladder: gh<_i321.Ladder>(),
            support: gh<_i265.RunSupport>(),
            committer: gh<_i88.Committer>(),
            gateRunner: gh<_i343.GateRunner>(),
            arbiter: gh<_i159.Arbiter>(),
            ledger: gh<_i496.Ledger>(),
          ),
        );
        gh.lazySingleton<_i377.SpecDisputes>(
          () => _i377.SpecDisputes(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            amender: gh<_i457.PlanAmender>(),
            issues: gh<_i50.SpecIssues>(),
            records: gh<_i1024.RunRecords>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i197.MutationPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            ledger: gh<_i496.Ledger>(),
            ladder: gh<_i321.Ladder>(),
            committer: gh<_i88.Committer>(),
            survivors: gh<_i197.MutationSurvivors>(),
            notes: gh<_i197.ReviewerNotes>(),
          ),
        );
        gh.lazySingleton<_i1068.FindingFixer>(
          () => _i1068.FindingFixer(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ledger: gh<_i496.Ledger>(),
            git: gh<_i811.GitRepositoryInterface>(),
            github: gh<_i983.GitHubRepositoryInterface>(),
            ladder: gh<_i321.Ladder>(),
            committer: gh<_i88.Committer>(),
            reporter: gh<_i803.GitHubReporter>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i75.GateDisputes>(
          () => _i75.GateDisputes(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            arbiter: gh<_i159.Arbiter>(),
            specDisputes: gh<_i377.SpecDisputes>(),
            records: gh<_i1024.RunRecords>(),
            ledger: gh<_i496.Ledger>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i524.GreenPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            ledger: gh<_i496.Ledger>(),
            ladder: gh<_i321.Ladder>(),
            arbiter: gh<_i159.Arbiter>(),
            committer: gh<_i88.Committer>(),
            records: gh<_i1024.RunRecords>(),
            specDisputes: gh<_i377.SpecDisputes>(),
            gateDisputes: gh<_i75.GateDisputes>(),
            gateRunner: gh<_i343.GateRunner>(),
            paths: gh<_i574.StatePaths>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i230.CheckPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ladder: gh<_i321.Ladder>(),
            gateRunner: gh<_i343.GateRunner>(),
            committer: gh<_i88.Committer>(),
            support: gh<_i265.RunSupport>(),
            reporter: gh<_i803.GitHubReporter>(),
            disputes: gh<_i75.GateDisputes>(),
          ),
        );
        gh.lazySingleton<_i636.CloneStage>(
          () => _i636.CloneStage(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            committer: gh<_i88.Committer>(),
            fixer: gh<_i1068.FindingFixer>(),
            records: gh<_i1024.RunRecords>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i1058.RedPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            ladder: gh<_i321.Ladder>(),
            committer: gh<_i88.Committer>(),
            disputes: gh<_i75.GateDisputes>(),
            probe: gh<_i53.RedProbe>(),
          ),
        );
        gh.lazySingleton<_i284.ChainGate>(
          () => _i284.ChainGate(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            ladder: gh<_i321.Ladder>(),
            gateRunner: gh<_i343.GateRunner>(),
            committer: gh<_i88.Committer>(),
            support: gh<_i265.RunSupport>(),
            lessons: gh<_i62.Lessons>(),
            clones: gh<_i636.CloneStage>(),
            ledger: gh<_i496.Ledger>(),
          ),
        );
        gh.lazySingleton<_i875.ReviewPipeline>(
          () => _i875.ReviewPipeline(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            agents: gh<_i56.AgentLauncher>(),
            diffs: gh<_i613.ReviewDiffs>(),
            skeptic: gh<_i904.Skeptic>(),
            poster: gh<_i57.ReviewPoster>(),
            fixer: gh<_i1068.FindingFixer>(),
            chainGate: gh<_i284.ChainGate>(),
            committer: gh<_i88.Committer>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i1007.ChainRun>(
          () => _i1007.ChainRun(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i521.Workspace>(),
            paths: gh<_i574.StatePaths>(),
            ledger: gh<_i496.Ledger>(),
            status: gh<_i323.StatusFile>(),
            preflighter: gh<_i685.Preflight>(),
            pipeline: gh<_i64.StepPipeline>(),
            chainGate: gh<_i284.ChainGate>(),
            review: gh<_i875.ReviewPipeline>(),
            wrap: gh<_i378.WrapUp>(),
            haltReporter: gh<_i103.HaltReporter>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
            dependencies: gh<_i81.Dependencies>(),
            reporter: gh<_i803.GitHubReporter>(),
            support: gh<_i265.RunSupport>(),
          ),
        );
      },
    );
  }
}

class _$MutationGateModule extends _i90.MutationGateModule {}
