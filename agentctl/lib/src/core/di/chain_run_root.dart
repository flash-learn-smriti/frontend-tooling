import 'dart:io' show stderr, stdout;

import 'package:get_it/get_it.dart';

import '../../agents/data/claude_cli.dart';
import '../../agents/domain/agent_env.dart';
import '../../chain/domain/entities/run_context.dart';
import '../../chain/domain/entities/run_state.dart';
import '../../chain/domain/gate_override.dart';
import '../../chain/domain/ledger.dart';
import '../../chain/domain/run_env.dart';
import '../../chain/domain/state_paths.dart';
import '../../chain/domain/status_file.dart';
import '../../chain/presentation/chain_run.dart';
import '../../chain/presentation/run/chain_run_scope.dart';
import '../../chain/presentation/run/run_config.dart';
import '../../feature/domain/secrets.dart';
import '../../gates/data/run_sh_launcher.dart';
import '../../gates/domain/gate_tooling.dart';
import '../../gates/domain/gates.dart';
import '../../github/data/repositories/board_repository.dart';
import '../../github/domain/repositories/git_hub_repository_interface.dart';
import '../../plan/domain/spec.dart' show selfHostingAtHead;
import '../../workspace/data/io_lock_store.dart';
import '../../workspace/data/io_process_control.dart';
import '../../workspace/data/io_shell.dart';
import '../../workspace/data/repositories/git_repository.dart';
import '../../workspace/data/repositories/io_config_files.dart';
import '../../workspace/data/system_clock.dart';
import '../../workspace/domain/clock.dart';
import '../../workspace/domain/host_environment.dart';
import '../../workspace/domain/host_tools.dart';
import '../../workspace/domain/locks.dart';
import '../../workspace/domain/repo.dart';
import '../../workspace/domain/repositories/git_repository_interface.dart';
import '../../workspace/domain/retry.dart';
import '../../workspace/domain/sdk_manifest.dart';
import '../../workspace/domain/supervisor.dart';
import '../../workspace/domain/trusted_root.dart';
import '../../workspace/domain/workspace.dart';
import '../result.dart';
import 'injection.dart';
import 'run_scope.dart';

/// Runs chain [chain] of [topic]. Holds the topic's lock and the machine lock
/// meanwhile: two runs may never share a worktree or the machine (W42).
/// [retry] runs on although nothing changed since the chain's last halt.
/// [gateOverride] replaces one halted gate's verdict, once.
/// [paths] and [machineLockPath] are for tests.
Future<int> runChainCommand(
  Workspace checkout,
  String topic,
  int chain, {
  bool retry = false,
  GateOverride? gateOverride,
  StatePaths? paths,
  String? machineLockPath,
  required HostEnvironment host,
}) async {
  final state =
      paths ?? StatePaths.forTopic(topic, host: host, files: checkout.files);
  // First, before any git, GitHub or agent: the OS frees these with the process.
  final locks = RunLock.acquireAll(
    [state.runLock, machineLockPath ?? StatePaths.machineLock(host: host)],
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
    for (final lock in locks) {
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
  GateOverride? gateOverride,
  required HostEnvironment host,
}) async {
  final supervisor = Supervisor(control: const IoProcessControl(SystemClock()));
  // Before anything runs git, a script or a compiler in the worktree.
  final ws = pinGitDir(
    Workspace(
      checkout.root,
      IoShell(supervisor: supervisor),
      files: checkout.files,
    ),
  );
  final git = GitRepository(ws, InfraRetry(clock: const SystemClock()));
  final selfHosting = await selfHostingAtHead(git, topic);
  final TrustedRoot root;
  try {
    root = await TrustedRoot.resolve(
      ws,
      selfHosting: selfHosting,
      env: host.all,
      gitFor: (w) => GitRepository(w, InfraRetry(clock: const SystemClock())),
    );
  } on RestartNeeded catch (e) {
    stderr.writeln('${e.reason}; restarting from the trusted root');
    return ChainRun.restartCode;
  }
  final changed = await Repo(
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
  final launcher = RunShLauncher(ws.shell, paths);
  await snapshotTooling(ws, paths, root: root);
  await requireTools(ws);
  final sdk = await resolveFlutterSdk(ws.shell, files: ws.files, host: host);
  await requireSdkUnchanged(ws.shell, sdk, host: host, files: ws.files);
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

  final common = commonEnv(
    topic: topic,
    chain: chain,
    worktree: ws.root,
    sdk: sdk,
    paths: paths,
    selfHosting: selfHosting,
  );
  final env = agentBaseEnv(sdk, common, host: host);
  final (board: config, :budgets, :ladder) = loadRunConfig(
    ws,
    root,
    configFiles: IoConfigFiles(ws.files),
  );
  // Everything sent to GitHub passes this; Repo.commit scans with the same set.
  final secrets = SecretSet.load(ws, environment: host.all);
  final getIt = GetIt.instance;
  configureDependencies(getIt);
  final clock = getIt<Clock>();
  final status = StatusFile(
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
  final tag = chain.toString().padLeft(2, '0');
  final ledger = Ledger(paths.ledger(tag), files: ws.files, clock: clock);
  // gh retries an outage the same way ChainRun's git and pub get do.
  final retry = InfraRetry(
    clock: clock,
    budget: budgets.infraRetry,
    log: stdout.writeln,
    record: ledger.record,
  );
  return withRunScope(
    getIt,
    ws: ws,
    retry: () => retry,
    paths: paths,
    ledger: ledger,
    body: () async {
      final ctx = RunContext(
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
        gates: SandboxedGates(
          ws,
          launcher: launcher,
          bin: paths.agentctlBin,
          env: {...common, 'AGENT_CACHE_DIR': paths.gateCacheDir},
          budgets: budgets,
        ),
        launcher: launcher,
        status: status,
        clock: clock,
      );
      final run = getIt<ChainRun>();
      return await runInterruptible(
        supervisor: supervisor,
        body: run.run,
        onInterrupt: run.recordInterrupt,
      );
    },
  );
}
