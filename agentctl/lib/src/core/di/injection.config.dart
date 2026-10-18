// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:agentctl/src/chain/domain/entities/run_context.dart' as _i1027;
import 'package:agentctl/src/chain/domain/entities/run_state.dart' as _i38;
import 'package:agentctl/src/chain/domain/phase.dart' as _i35;
import 'package:agentctl/src/chain/presentation/agents/agent_launcher.dart'
    as _i56;
import 'package:agentctl/src/chain/presentation/agents/arbiter.dart' as _i159;
import 'package:agentctl/src/chain/presentation/agents/budget_guard.dart'
    as _i589;
import 'package:agentctl/src/chain/presentation/agents/ladder.dart' as _i321;
import 'package:agentctl/src/chain/presentation/agents/ladder_attempt.dart'
    as _i305;
import 'package:agentctl/src/chain/presentation/agents/lessons.dart' as _i62;
import 'package:agentctl/src/chain/presentation/chain_run.dart' as _i1007;
import 'package:agentctl/src/chain/presentation/gates/chain_gate.dart' as _i283;
import 'package:agentctl/src/chain/presentation/gates/gate_runner.dart'
    as _i342;
import 'package:agentctl/src/chain/presentation/phases/check_phase.dart'
    as _i230;
import 'package:agentctl/src/chain/presentation/phases/green_phase.dart'
    as _i524;
import 'package:agentctl/src/chain/presentation/phases/polish_phase.dart'
    as _i1055;
import 'package:agentctl/src/chain/presentation/phases/red_phase.dart'
    as _i1058;
import 'package:agentctl/src/chain/presentation/phases/snap_phase.dart'
    as _i328;
import 'package:agentctl/src/chain/presentation/phases/step_pipeline.dart'
    as _i64;
import 'package:agentctl/src/chain/presentation/report/github_reporter.dart'
    as _i803;
import 'package:agentctl/src/chain/presentation/review/finding_fixer.dart'
    as _i1068;
import 'package:agentctl/src/chain/presentation/review/review_diffs.dart'
    as _i613;
import 'package:agentctl/src/chain/presentation/review/review_pipeline.dart'
    as _i875;
import 'package:agentctl/src/chain/presentation/review/review_poster.dart'
    as _i57;
import 'package:agentctl/src/chain/presentation/review/skeptic.dart' as _i904;
import 'package:agentctl/src/chain/presentation/run/committer.dart' as _i89;
import 'package:agentctl/src/chain/presentation/run/dependencies.dart' as _i81;
import 'package:agentctl/src/chain/presentation/run/halt_reporter.dart'
    as _i103;
import 'package:agentctl/src/chain/presentation/run/preflight.dart' as _i685;
import 'package:agentctl/src/chain/presentation/run/run_records.dart' as _i1024;
import 'package:agentctl/src/chain/presentation/run/run_support.dart' as _i265;
import 'package:agentctl/src/chain/presentation/run/wrap_up.dart' as _i378;
import 'package:agentctl/src/gates/data/run_sh_launcher.dart' as _i653;
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart' as _i768;
import 'package:agentctl/src/github/data/repositories/github_repository.dart'
    as _i558;
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart'
    as _i983;
import 'package:agentctl/src/orchestrator/claude.dart' as _i58;
import 'package:agentctl/src/orchestrator/gate_runner.dart' as _i527;
import 'package:agentctl/src/orchestrator/github.dart' as _i43;
import 'package:agentctl/src/orchestrator/ledger.dart' as _i137;
import 'package:agentctl/src/orchestrator/paths.dart' as _i561;
import 'package:agentctl/src/orchestrator/repo.dart' as _i410;
import 'package:agentctl/src/orchestrator/retry.dart' as _i129;
import 'package:agentctl/src/orchestrator/status.dart' as _i1071;
import 'package:agentctl/src/shell.dart' as _i427;
import 'package:agentctl/src/workspace.dart' as _i30;
import 'package:agentctl/src/workspace/data/io_file_store.dart' as _i824;
import 'package:agentctl/src/workspace/data/io_lock_store.dart' as _i88;
import 'package:agentctl/src/workspace/data/io_process_control.dart' as _i636;
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart'
    as _i909;
import 'package:agentctl/src/workspace/data/system_clock.dart' as _i742;
import 'package:agentctl/src/workspace/domain/clock.dart' as _i1015;
import 'package:agentctl/src/workspace/domain/file_store.dart' as _i117;
import 'package:agentctl/src/workspace/domain/lock_store.dart' as _i967;
import 'package:agentctl/src/workspace/domain/process_control.dart' as _i611;
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart'
    as _i811;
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
    gh.factory<_i811.GitRepositoryInterface>(
      () => _i909.GitRepository(gh<_i30.Workspace>(), gh<_i129.InfraRetry>()),
    );
    gh.factory<_i983.GitHubRepositoryInterface>(
      () =>
          _i558.GitHubRepository(gh<_i30.Workspace>(), gh<_i129.InfraRetry>()),
    );
    gh.lazySingleton<_i117.FileStore>(() => const _i824.IoFileStore());
    gh.factory<_i768.SandboxLauncher>(
      () => _i653.RunShLauncher(gh<_i427.Shell>(), gh<_i561.StatePaths>()),
    );
    gh.lazySingleton<_i1015.Clock>(() => const _i742.SystemClock());
    gh.lazySingleton<_i967.LockStore>(() => const _i88.IoLockStore());
    gh.lazySingleton<_i611.ProcessControl>(
      () => _i636.IoProcessControl(gh<_i1015.Clock>()),
    );
    return this;
  }

  // initializes the registration of run-scope dependencies inside of GetIt
  _i174.GetIt initRunScope({_i174.ScopeDisposeFunc? dispose}) {
    return _i526.GetItHelper(this).initScope(
      'run',
      dispose: dispose,
      init: (_i526.GetItHelper gh) {
        gh.lazySingleton<_i1024.RunRecords>(
          () => _i1024.RunRecords(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
          ),
        );
        gh.lazySingleton<_i265.RunSupport>(
          () => _i265.RunSupport(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            repo: gh<_i410.Repo>(),
            infra: gh<_i129.InfraRetry>(),
            status: gh<_i1071.StatusFile>(),
            clock: gh<_i1015.Clock>(),
          ),
        );
        gh.lazySingleton<_i589.BudgetGuard>(
          () => _i589.BudgetGuard(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ledger: gh<_i137.Ledger>(),
          ),
        );
        gh.lazySingleton<_i89.Committer>(
          () => _i89.Committer(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            repo: gh<_i410.Repo>(),
            launcher: gh<_i768.SandboxLauncher>(),
          ),
        );
        gh.lazySingleton<_i613.ReviewDiffs>(
          () => _i613.ReviewDiffs(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            git: gh<_i811.GitRepositoryInterface>(),
            committer: gh<_i89.Committer>(),
          ),
        );
        gh.lazySingleton<_i81.Dependencies>(
          () => _i81.Dependencies(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            infra: gh<_i129.InfraRetry>(),
          ),
        );
        gh.lazySingleton<_i56.AgentLauncher>(
          () => _i56.AgentLauncher(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ledger: gh<_i137.Ledger>(),
            runner: gh<_i58.AgentRunner>(),
            status: gh<_i1071.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
          ),
        );
        gh.lazySingleton<_i803.GitHubReporter>(
          () => _i803.GitHubReporter(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            repo: gh<_i410.Repo>(),
            ledger: gh<_i137.Ledger>(),
            github: gh<_i43.GitHub>(),
            status: gh<_i1071.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            records: gh<_i1024.RunRecords>(),
          ),
        );
        gh.lazySingleton<_i62.Lessons>(
          () => _i62.Lessons(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            ledger: gh<_i137.Ledger>(),
            repo: gh<_i410.Repo>(),
            agents: gh<_i56.AgentLauncher>(),
            records: gh<_i1024.RunRecords>(),
            support: gh<_i265.RunSupport>(),
          ),
        );
        gh.lazySingleton<_i378.WrapUp>(
          () => _i378.WrapUp(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            repo: gh<_i410.Repo>(),
            ledger: gh<_i137.Ledger>(),
            github: gh<_i43.GitHub>(),
            status: gh<_i1071.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            agents: gh<_i56.AgentLauncher>(),
            committer: gh<_i89.Committer>(),
            support: gh<_i265.RunSupport>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i342.GateRunner>(
          () => _i342.GateRunner(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            ledger: gh<_i137.Ledger>(),
            gates: gh<_i527.Gates>(),
            status: gh<_i1071.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            dependencies: gh<_i81.Dependencies>(),
          ),
        );
        gh.lazySingleton<_i57.ReviewPoster>(
          () => _i57.ReviewPoster(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            repo: gh<_i410.Repo>(),
            github: gh<_i43.GitHub>(),
            support: gh<_i265.RunSupport>(),
          ),
        );
        gh.lazySingleton<_i685.Preflight>(
          () => _i685.Preflight(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            repo: gh<_i410.Repo>(),
            github: gh<_i43.GitHub>(),
            support: gh<_i265.RunSupport>(),
            committer: gh<_i89.Committer>(),
            dependencies: gh<_i81.Dependencies>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i904.Skeptic>(
          () => _i904.Skeptic(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            ledger: gh<_i137.Ledger>(),
            agents: gh<_i56.AgentLauncher>(),
            diffs: gh<_i613.ReviewDiffs>(),
            committer: gh<_i89.Committer>(),
          ),
        );
        gh.lazySingleton<_i103.HaltReporter>(
          () => _i103.HaltReporter(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            repo: gh<_i410.Repo>(),
            ledger: gh<_i137.Ledger>(),
            github: gh<_i43.GitHub>(),
            status: gh<_i1071.StatusFile>(),
            clock: gh<_i1015.Clock>(),
            support: gh<_i265.RunSupport>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i328.SnapPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            support: gh<_i265.RunSupport>(),
            committer: gh<_i89.Committer>(),
            gateRunner: gh<_i342.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i159.Arbiter>(
          () => _i159.Arbiter(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            git: gh<_i811.GitRepositoryInterface>(),
            agents: gh<_i56.AgentLauncher>(),
            gateRunner: gh<_i342.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i305.LadderAttempt>(
          () => _i305.LadderAttempt(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ledger: gh<_i137.Ledger>(),
            agents: gh<_i56.AgentLauncher>(),
            gateRunner: gh<_i342.GateRunner>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
          ),
        );
        gh.lazySingleton<_i321.Ladder>(
          () => _i321.Ladder(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ledger: gh<_i137.Ledger>(),
            attempts: gh<_i305.LadderAttempt>(),
            arbiter: gh<_i159.Arbiter>(),
            budgetGuard: gh<_i589.BudgetGuard>(),
            agents: gh<_i56.AgentLauncher>(),
            gateRunner: gh<_i342.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i283.ChainGate>(
          () => _i283.ChainGate(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            git: gh<_i811.GitRepositoryInterface>(),
            ladder: gh<_i321.Ladder>(),
            gateRunner: gh<_i342.GateRunner>(),
            committer: gh<_i89.Committer>(),
            support: gh<_i265.RunSupport>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i524.GreenPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            repo: gh<_i410.Repo>(),
            github: gh<_i43.GitHub>(),
            ledger: gh<_i137.Ledger>(),
            ladder: gh<_i321.Ladder>(),
            arbiter: gh<_i159.Arbiter>(),
            committer: gh<_i89.Committer>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i230.CheckPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ladder: gh<_i321.Ladder>(),
            gateRunner: gh<_i342.GateRunner>(),
            committer: gh<_i89.Committer>(),
            support: gh<_i265.RunSupport>(),
            reporter: gh<_i803.GitHubReporter>(),
          ),
        );
        gh.lazySingleton<_i1068.FindingFixer>(
          () => _i1068.FindingFixer(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ledger: gh<_i137.Ledger>(),
            git: gh<_i811.GitRepositoryInterface>(),
            github: gh<_i43.GitHub>(),
            ladder: gh<_i321.Ladder>(),
            committer: gh<_i89.Committer>(),
            reporter: gh<_i803.GitHubReporter>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i1055.PolishPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ladder: gh<_i321.Ladder>(),
            support: gh<_i265.RunSupport>(),
            committer: gh<_i89.Committer>(),
            gateRunner: gh<_i342.GateRunner>(),
          ),
        );
        gh.lazySingleton<_i35.Phase>(
          () => _i1058.RedPhase(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            ladder: gh<_i321.Ladder>(),
            committer: gh<_i89.Committer>(),
          ),
        );
        gh.lazySingleton<_i875.ReviewPipeline>(
          () => _i875.ReviewPipeline(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            agents: gh<_i56.AgentLauncher>(),
            diffs: gh<_i613.ReviewDiffs>(),
            skeptic: gh<_i904.Skeptic>(),
            poster: gh<_i57.ReviewPoster>(),
            fixer: gh<_i1068.FindingFixer>(),
            chainGate: gh<_i283.ChainGate>(),
            committer: gh<_i89.Committer>(),
            records: gh<_i1024.RunRecords>(),
            reporter: gh<_i803.GitHubReporter>(),
            lessons: gh<_i62.Lessons>(),
          ),
        );
        gh.lazySingleton<_i1007.ChainRun>(
          () => _i1007.ChainRun(
            ctx: gh<_i1027.RunContext>(),
            store: gh<_i38.RunStateStore>(),
            ws: gh<_i30.Workspace>(),
            paths: gh<_i561.StatePaths>(),
            ledger: gh<_i137.Ledger>(),
            status: gh<_i1071.StatusFile>(),
            preflighter: gh<_i685.Preflight>(),
            pipeline: gh<_i64.StepPipeline>(),
            chainGate: gh<_i283.ChainGate>(),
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
