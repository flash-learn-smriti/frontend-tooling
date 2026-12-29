import 'dart:io' show stderr, stdout;

import 'package:agentctl/src/agents/data/claude_cli.dart';
import 'package:agentctl/src/agents/domain/agent_env.dart';
import 'package:agentctl/src/chain/domain/entities/agentctl_config.dart';
import 'package:agentctl/src/chain/domain/entities/budgets.dart';
import 'package:agentctl/src/chain/domain/entities/ladder_config.dart';
import 'package:agentctl/src/chain/domain/entities/run_context.dart';
import 'package:agentctl/src/chain/domain/entities/run_state.dart';
import 'package:agentctl/src/chain/domain/gate_override.dart';
import 'package:agentctl/src/chain/domain/ledger.dart';
import 'package:agentctl/src/chain/domain/run_env.dart';
import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/chain/domain/status_file.dart';
import 'package:agentctl/src/chain/presentation/chain_run.dart';
import 'package:agentctl/src/chain/presentation/run/chain_run_scope.dart';
import 'package:agentctl/src/chain/presentation/run/run_config.dart';
import 'package:agentctl/src/core/di/injection.dart';
import 'package:agentctl/src/core/di/run_scope.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/feature/domain/secrets.dart';
import 'package:agentctl/src/gates/data/run_sh_launcher.dart';
import 'package:agentctl/src/gates/domain/direct_gates.dart';
import 'package:agentctl/src/gates/domain/gate_tooling.dart';
import 'package:agentctl/src/gates/domain/gates.dart';
import 'package:agentctl/src/gates/domain/tiered_gates.dart';
import 'package:agentctl/src/github/data/repositories/board_repository.dart';
import 'package:agentctl/src/github/domain/repositories/git_hub_repository_interface.dart';
import 'package:agentctl/src/plan/domain/spec.dart' show selfHostingAtHead;
import 'package:agentctl/src/workspace/data/io/io_lock_store.dart';
import 'package:agentctl/src/workspace/data/io/io_process_control.dart';
import 'package:agentctl/src/workspace/data/io/io_shell.dart';
import 'package:agentctl/src/workspace/data/io/system_clock.dart';
import 'package:agentctl/src/workspace/data/repositories/git_repository.dart';
import 'package:agentctl/src/workspace/data/repositories/io_config_files.dart';
import 'package:agentctl/src/workspace/domain/clock.dart';
import 'package:agentctl/src/workspace/domain/host_environment.dart';
import 'package:agentctl/src/workspace/domain/host_tools.dart';
import 'package:agentctl/src/workspace/domain/locks.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/repositories/git_repository_interface.dart';
import 'package:agentctl/src/workspace/domain/retry.dart';
import 'package:agentctl/src/workspace/domain/sdk_manifest.dart';
import 'package:agentctl/src/workspace/domain/supervisor.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:get_it/get_it.dart';

// quality-ignore: parameter-count — runChainCommand and its inner _runChain take host, retry, gate override and state paths as independent named options of one command

Future<int> runChainCommand(
  Workspace checkout,
  String topic,
  int chain, {
  required HostEnvironment host,
  bool retry = false,
  GateOverride? gateOverride,
  StatePaths? paths,
  String? machineLockPath,
}) async {
  final StatePaths state =
      paths ?? StatePaths.forTopic(topic, host: host, files: checkout.files);
  final List<RunLock> locks = RunLock.acquireAll(
    <String>[
      state.runLock,
      machineLockPath ?? StatePaths.machineLock(host: host),
    ],
    locks: const IoLockStore(),
    clock: const SystemClock(),
  );
  try {
    return await _runChain(
      checkout,
      topic,
      chain,
      state,
      retryHalt: retry,
      gateOverride: gateOverride,
      host: host,
    );
  } finally {
    for (final RunLock lock in locks) {
      lock.release();
    }
  }
}

Future<int> _runChain(
  Workspace checkout,
  String topic,
  int chain,
  StatePaths paths, {
  required bool retryHalt,
  required HostEnvironment host,
  GateOverride? gateOverride,
}) async {
  final Supervisor supervisor = Supervisor(
    control: const IoProcessControl(SystemClock()),
  );
  final Workspace ws = pinGitDir(
    Workspace(
      checkout.root,
      IoShell(supervisor: supervisor),
      files: checkout.files,
    ),
  );
  final GitRepository git = GitRepository(
    ws,
    InfraRetry(clock: const SystemClock()),
  );
  final bool selfHosting = await selfHostingAtHead(git, topic);
  final TrustedRoot root;
  try {
    root = await TrustedRoot.resolve(
      ws,
      selfHosting: selfHosting,
      env: host.all,
      gitFor: (Workspace w) =>
          GitRepository(w, InfraRetry(clock: const SystemClock())),
    );
  } on RestartNeeded catch (e) {
    stderr.writeln('${e.reason}; restarting from the trusted root');
    return ChainRun.restartCode;
  }
  final List<String> changed = await Repo(
    ws,
    git: git,
    environment: host.all,
  ).protectedChanges(selfHosting: selfHosting);
  if (changed.isNotEmpty) {
    throw GateError(
      'protected paths differ from HEAD: ${changed.take(10).join(', ')}\n'
      'Agents and gates cannot write them. Inspect the change, then commit '
      'it with an "Agent-Phase: human" trailer or discard it.',
    );
  }
  paths.ensure();
  final RunShLauncher launcher = RunShLauncher(ws.shell, paths);
  await snapshotTooling(ws, paths, root: root);
  await requireTools(ws);
  final String sdk = await resolveHostSdk(
    ws.shell,
    files: ws.files,
    host: host,
  );
  await requireSdkUnchanged(sdk, host: host, files: ws.files);
  await requireGateSandbox(ws, sdk, launcher);
  await compileAgentctl(ws, paths, root: root);
  writeSettings(
    paths,
    await sandboxLayout(
      ws,
      sdk,
      control: const IoProcessControl(SystemClock()),
      host: host,
      git: git,
    ),
    files: ws.files,
    selfHosting: selfHosting,
  );

  final Map<String, String> common = commonEnv(
    topic: topic,
    chain: chain,
    worktree: ws.root,
    sdk: sdk,
    paths: paths,
    selfHosting: selfHosting,
  );
  final Map<String, String> env = agentBaseEnv(sdk, common, host: host);
  final (
    board: AgentctlConfig? config,
    :Budgets budgets,
    :LadderConfig ladder,
  ) = loadRunConfig(
    ws,
    root,
    configFiles: IoConfigFiles(ws.files),
  );
  final SecretSet secrets = SecretSet.load(ws, environment: host.all);
  if (secrets.warning case final String warning) {
    stderr.writeln(warning);
  }
  final GetIt getIt = GetIt.instance;
  configureDependencies(getIt);
  final Clock clock = getIt<Clock>();
  final StatusFile status = StatusFile(
    paths.status,
    clock: clock,
    files: ws.files,
    onWrite: () => InProgress.refresh(
      paths.inProgress,
      clock.now(),
      files: ws.files,
      clock: clock,
    ),
  );
  final String tag = chain.toString().padLeft(2, '0');
  final Ledger ledger = Ledger(
    paths.ledger(tag),
    files: ws.files,
    clock: clock,
  );
  final InfraRetry retry = InfraRetry(
    clock: clock,
    budget: budgets.infraRetry,
    log: stdout.writeln,
    record: ledger.record,
  );
  final Map<String, String> gateEnv = <String, String>{
    ...common,
    'AGENT_CACHE_DIR': paths.gateCacheDir,
  };
  return withRunScope(
    getIt,
    ws: ws,
    retry: () => retry,
    paths: paths,
    ledger: ledger,
    body: () async {
      final RunContext ctx = RunContext(
        topic: topic,
        chainNumber: chain,
        selfHosting: selfHosting,
        budgets: budgets,
        ladderConfig: ladder,
        sdk: sdk,
        retry: retryHalt,
        historyPath: StatePaths.history(host: host),
        log: stdout.writeln,
        started: clock.now(),
        gateOverride: gateOverride,
        root: root,
        board: config == null
            ? null
            : BoardRepository(ws, config.board, retry: retry),
        supervisor: supervisor,
        ledger: ledger,
      );
      pushChainRunScope(
        getIt,
        ctx: ctx,
        initial: RunState(
          baseRef: 'origin/${ctx.featBranch}',
          prBase: ctx.featBranch,
        ),
        git: getIt<GitRepositoryInterface>(),
        github: RedactingGitHub(
          getIt<GitHubRepositoryInterface>(),
          secrets,
          ledger,
        ),
        repo: Repo(
          ws,
          git: getIt<GitRepositoryInterface>(),
          secrets: secrets,
          environment: host.all,
          log: stdout.writeln,
          record: ledger.record,
          read: root.read,
        ),
        runner: ClaudeCli(
          worktree: ws.root,
          baseEnv: env,
          transcriptPath: paths.log,
          clock: const SystemClock(),
          control: const IoProcessControl(SystemClock()),
          files: ws.files,
          log: stdout.writeln,
          idleLimit: budgets.agentIdle,
          maxLimit: budgets.agentMax,
          supervisor: supervisor,
          onActivity: status.touch,
        ),
        gates: TieredGates(
          sandboxed: SandboxedGates(
            ws,
            launcher: launcher,
            bin: paths.agentctlBin,
            env: gateEnv,
            budgets: budgets,
          ),
          direct: DirectGates(
            ws,
            bin: paths.agentctlBin,
            env: gateEnv,
            budgets: budgets,
          ),
        ),
        launcher: launcher,
        status: status,
        clock: clock,
      );
      final ChainRun run = getIt<ChainRun>();
      return await runInterruptible(
        supervisor: supervisor,
        body: run.run,
        onInterrupt: run.recordInterrupt,
      );
    },
  );
}
