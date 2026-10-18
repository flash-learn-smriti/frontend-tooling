import 'dart:convert';
import 'dart:io' show Platform, stderr, stdout;

import 'package:get_it/get_it.dart';
import 'package:path/path.dart' as p;

import '../chain/domain/entities/run_context.dart';
import '../chain/domain/entities/run_state.dart';
import '../chain/presentation/chain_run.dart';
import '../chain/presentation/run/chain_run_scope.dart';
import '../config.dart';
import '../core/di/injection.dart';
import '../core/di/run_scope.dart';
import '../core/failure_bridge.dart';
import '../gates/data/run_sh_launcher.dart';
import '../gates/domain/sandbox_launcher.dart';
import '../github/data/repositories/board_repository.dart';
import '../github/domain/repositories/git_hub_repository_interface.dart';
import '../result.dart';
import '../shell.dart';
import '../spec.dart' show selfHostingAtHead;
import '../workspace.dart';
import '../workspace/data/io_file_store.dart';
import '../workspace/data/io_process_control.dart';
import '../workspace/data/repositories/config_repository.dart';
import '../workspace/data/repositories/git_repository.dart';
import '../workspace/data/system_clock.dart';
import '../workspace/domain/clock.dart';
import '../workspace/domain/file_store.dart';
import '../workspace/domain/process_control.dart';
import '../workspace/domain/repositories/git_repository_interface.dart';
import 'agent_settings.dart';
import 'claude.dart';
import 'gate_override.dart';
import 'gate_runner.dart';
import 'ledger.dart';
import 'locks.dart';
import 'paths.dart';
import 'repo.dart';
import 'retry.dart';
import 'roles.dart';
import 'sdk_manifest.dart';
import 'secrets.dart';
import 'state_file.dart';
import 'status.dart';
import 'supervisor.dart';
import 'trusted_root.dart';

const requiredTools = [
  'git',
  'claude',
  'bwrap',
  'socat',
  'gh',
  'just',
  'jq',
  'flutter',
];

/// The gate sandbox's fixed PATH after the SDK (`sandbox/run.sh`); the agent
/// sandbox hides \$HOME, so a tool installed there is missing in both.
const sandboxPath = ['/usr/local/bin', '/usr/bin', '/bin'];

/// Tools gates and agents run inside a sandbox, from [sandboxPath].
const sandboxTools = ['bash', 'git', 'just'];

List<String> toolsOffSandboxPath(bool Function(String path) exists) => [
  for (final t in sandboxTools)
    if (!sandboxPath.any((d) => exists('$d/$t'))) t,
];

/// Environment variables an agent (and so its sandboxed Bash) may see. Tokens
/// and sockets in the operator's shell stay out.
bool _passThrough(String key) =>
    const {
      'HOME',
      'USER',
      'LOGNAME',
      'SHELL',
      'LANG',
      'LC_ALL',
      'LC_CTYPE',
      'TERM',
      'COLORTERM',
      'TMPDIR',
    }.contains(key) ||
    key.startsWith('ANTHROPIC_') ||
    key.startsWith('CLAUDE_');

/// The environment an agent launches with: the operator's pass-through variables, the SDK on
/// PATH and [common].
Map<String, String> agentBaseEnv(String sdk, Map<String, String> common) => {
  for (final e in Platform.environment.entries)
    if (_passThrough(e.key)) e.key: e.value,
  'PATH': '$sdk/bin:${Platform.environment['PATH']}',
  ...common,
};

Future<void> requireTools(Workspace ws) async {
  final missing = <String>[];
  for (final t in requiredTools) {
    if (!(await ws.run('bash', ['-c', 'command -v $t'])).ok) missing.add(t);
  }
  if (missing.isNotEmpty) {
    throw GateError(
      'missing tools: ${missing.join(', ')}'
      '${missing.contains('gh') ? '\n  gh: install it (e.g. `mise use -g gh`), then `gh auth login`' : ''}',
    );
  }
  final off = toolsOffSandboxPath(ws.files.exists);
  if (off.isNotEmpty) {
    throw GateError(
      'not installed system-wide: ${off.join(', ')}. The sandboxes hide '
      '\$HOME and only search ${sandboxPath.join(':')}; install them there.',
    );
  }
  if (!(await ws.run('gh', ['auth', 'status'])).ok) {
    throw GateError('gh is not logged in: run `gh auth login`');
  }
}

/// Runs `flutter --version` in the gate sandbox ([launcher]), so a host where
/// bubblewrap can't create user namespaces (a hardened kernel,
/// `max_user_namespaces=0`) or can't overlay the SDK stops here.
Future<void> requireGateSandbox(
  Workspace ws,
  String sdk,
  SandboxLauncher launcher,
) async {
  final r = await launcher.run(
    ['flutter', '--version'],
    cwd: ws.root,
    env: {'AGENT_SDK': sdk},
  );
  if (!r.ok) {
    throw GateError(
      'the gate sandbox (bubblewrap) does not run on this host. It needs '
      'unprivileged user namespaces and bubblewrap $minBubblewrap or newer '
      '(--tmp-overlay); there is no fallback to a writable SDK:\n'
      '${tail(r.output, 10)}',
    );
  }
}

/// The first bubblewrap with `--overlay-src` and `--tmp-overlay` (W60).
const minBubblewrap = '0.11';

/// [ws] with its git dir resolved from `.git` once, so a pointer an agent
/// rewrote later can't redirect the orchestrator's git. A `.git` file whose
/// target lies inside the worktree is refused: agents could have written it.
Workspace pinGitDir(Workspace ws) {
  final root = ws.files.resolveLinks(ws.root).orThrow();
  final dotGit = p.join(root, '.git');
  final dir = gitDirOf(root, files: ws.files);
  if (dir == null) throw GateError('$dotGit leads to no git dir');
  if (ws.files.type(dotGit) == EntryType.file &&
      (dir == root || p.isWithin(root, dir))) {
    throw GateError(
      '$dotGit points inside the worktree ($dir); a worktree\'s git '
      'dir lives in the main checkout\'s',
    );
  }
  return Workspace(ws.root, ws.shell, gitDir: dir);
}

/// The hooks agents run with, as named in the role settings.
const trustedHooks = [
  'session_start.sh',
  'pre_bash.sh',
  'pre_edit.sh',
  'pre_read.sh',
  'post_edit.sh',
];

/// Writes the gate sandbox script and [trustedHooks] into
/// [StatePaths.toolingDir], read from [root] under self hosting (a merge-base
/// no agent could write) and as committed at HEAD otherwise: only the
/// orchestrator commits, and no phase's scope allows `tool/`. Under self
/// hosting the trusted `config.yaml` also goes into [StatePaths.binDir], which
/// the gate sandbox mounts read-only.
Future<void> snapshotTooling(
  Workspace ws,
  StatePaths paths, {
  TrustedRoot? root,
}) async {
  final trusted = root != null && root.ref != null;
  final dir = paths.toolingDir;
  ws.files.delete(dir, recursive: true).orThrow();
  ws.files.createDir(dir).orThrow();
  final written = <String>[];
  for (final rel in [
    'tool/agentctl/sandbox/run.sh',
    for (final h in trustedHooks) 'tool/agentctl/hooks/$h',
  ]) {
    final String text;
    if (trusted) {
      text = root.read(rel);
    } else {
      final r = await ws.git(['show', 'HEAD:$rel']);
      if (!r.ok) throw GateError('git show HEAD:$rel failed: ${r.stderr}');
      text = r.stdout;
    }
    final path = p.join(dir, p.basename(rel));
    writeAtomic(path, text, files: ws.files);
    written.add(path);
  }
  final r = await ws.shell.run('chmod', ['0755', ...written]);
  if (!r.ok) {
    throw GateError('chmod of the tooling snapshot failed: ${r.stderr}');
  }
  if (trusted) {
    writeAtomic(
      p.join(paths.binDir, 'config.yaml'),
      root.read('tool/agentctl/config.yaml'),
      files: ws.files,
    );
  }
}

/// Compiles agentctl for gates and hooks, once per source change. Under self
/// hosting it is the launcher's binary of [root] when that one is for
/// [TrustedRoot.ref], else the root's sources; never the worktree's.
Future<void> compileAgentctl(
  Workspace ws,
  StatePaths paths, {
  TrustedRoot? root,
}) async {
  final ref = root?.ref;
  if (root != null && ref != null) {
    await _compileTrusted(ws, paths, root, ref);
    return;
  }
  final sources = [
    for (final e
        in ws.files
            .list(ws.abs('tool/agentctl/lib'), recursive: true)
            .orThrow())
      if (e.type == EntryType.file && e.path.endsWith('.dart')) e.path,
    ws.abs('tool/agentctl/bin/agentctl.dart'),
  ]..sort();
  var h = 0x811c9dc5;
  for (final f in sources) {
    for (final b in ws.files.readBytes(f).orThrow()) {
      h = ((h ^ b) * 0x01000193) & 0xffffffff;
    }
  }
  final hash = h.toRadixString(16);
  final stamp = '${paths.agentctlBin}.stamp';
  if (ws.files.exists(paths.agentctlBin) &&
      ws.files.exists(stamp) &&
      ws.files.read(stamp).getOrElse((_) => '') == hash) {
    return;
  }
  stdout.writeln('… compiling agentctl for the gate sandbox');
  final r = await ws.run('dart', [
    'compile',
    'exe',
    'tool/agentctl/bin/agentctl.dart',
    '-o',
    paths.agentctlBin,
  ]);
  if (!r.ok) throw GateError('dart compile exe failed:\n${r.output}');
  writeAtomic(stamp, hash, files: ws.files);
}

Future<void> _compileTrusted(
  Workspace ws,
  StatePaths paths,
  TrustedRoot root,
  String ref,
) async {
  final stamp = '${paths.agentctlBin}.stamp';
  final mark = 'trusted:$ref';
  final files = ws.files;
  if (files.exists(paths.agentctlBin) &&
      files.exists(stamp) &&
      files.read(stamp).getOrElse((_) => '') == mark) {
    return;
  }
  final launcherSha = '${paths.trustedBin}.sha';
  if (files.exists(paths.trustedBin) &&
      files.exists(launcherSha) &&
      files.read(launcherSha).getOrElse((_) => '').trim() == ref) {
    final tmp = '${paths.agentctlBin}.tmp';
    files.copy(paths.trustedBin, tmp).orThrow();
    files.rename(tmp, paths.agentctlBin).orThrow();
  } else {
    stdout.writeln('… compiling agentctl from the trusted root');
    final r = await ws.shell.run('dart', [
      'compile',
      'exe',
      'tool/agentctl/bin/agentctl.dart',
      '-o',
      paths.agentctlBin,
    ], cwd: root.dir);
    if (!r.ok) throw GateError('dart compile exe failed:\n${r.output}');
  }
  writeAtomic(stamp, mark, files: files);
}

Future<SandboxLayout> sandboxLayout(
  Workspace ws,
  String sdk, {
  ProcessControl control = const IoProcessControl(SystemClock()),
}) async {
  final common = (await ws.git(['rev-parse', '--git-common-dir'])).stdout
      .trim();
  final uid = await control.userId().orThrow();
  final tmpNames = ws.files.exists('/tmp')
      ? [
          for (final e in ws.files.list('/tmp').getOrElse((_) => []))
            p.basename(e.path),
        ]
      : <String>[];
  final sysctl = ws.files.read(
    '/proc/sys/kernel/apparmor_restrict_unprivileged_userns',
  );
  return SandboxLayout(
    worktree: ws.root,
    gitCommonDir: ws.files
        .resolveLinks(p.isAbsolute(common) ? common : ws.abs(common))
        .orThrow(),
    sdk: sdk,
    home: Platform.environment['HOME']!,
    hostSockets: [
      for (final path in hostSocketCandidates(uid, tmpNames))
        if (ws.files.type(path, followLinks: false) != EntryType.notFound) path,
    ],
    allowAllUnixSockets: needsUnixSocketWorkaround(
      sysctl.fold((_) => null, (v) => v),
      nestedUsernsBlocked: await control.nestedUsernsBlocked(),
    ),
    sdkEntries: listSdkEntries(sdk),
  );
}

/// Writes one settings file per role; they live outside the worktree so no
/// agent can loosen the next agent's sandbox.
void writeSettings(
  StatePaths paths,
  SandboxLayout layout, {
  FileStore files = const IoFileStore(),
  bool selfHosting = false,
}) {
  for (final r in roles.values) {
    writeAtomic(
      paths.settings(r.name),
      const JsonEncoder.withIndent('  ').convert(
        agentSettings(
          layout,
          r,
          tooling: paths.toolingDir,
          selfHosting: selfHosting,
        ),
      ),
      files: files,
    );
  }
}

/// What a run reads from `config.yaml`.
typedef RunConfig = ({
  AgentctlConfig? board,
  Budgets budgets,
  LadderConfig ladder,
});

/// The `config.yaml` loads of a chain run, read through [root]: under self
/// hosting nothing an agent wrote in it steers the run.
RunConfig loadRunConfig(Workspace ws, TrustedRoot root) {
  final config = ConfigRepository(
    p.join(root.dir, 'tool/agentctl/config.yaml'),
    files: ws.files,
  );
  return (
    board: config.board().orThrow(),
    budgets: config.budgets().orThrow(),
    ladder: config.ladder().orThrow(),
  );
}

/// The root a command about [topic] reads agentctl's own files from: the
/// worktree, or under self hosting the launcher's trusted root. [env] is for
/// tests.
Future<TrustedRoot> topicRoot(
  Workspace ws,
  String topic, {
  Map<String, String>? env,
}) async => TrustedRoot.resolve(
  ws,
  selfHosting: await selfHostingAtHead(ws, topic),
  env: env ?? Platform.environment,
);

/// The environment every launch and gate of a run shares. Hooks and the gate
/// sandbox learn self hosting from `AGENT_SELF_HOSTING`.
Map<String, String> commonEnv({
  required String topic,
  required int chain,
  required String worktree,
  required String sdk,
  required StatePaths paths,
  required bool selfHosting,
}) => {
  'AGENT_TOPIC': topic,
  'AGENT_CHAIN': chain.toString().padLeft(2, '0'),
  'AGENT_WT': worktree,
  'AGENT_STATE_DIR': paths.dir,
  'AGENT_SDK': sdk,
  'AGENT_BIN': paths.agentctlBin,
  'AGENT_BIN_DIR': paths.binDir,
  'AGENT_TOOLING': paths.toolingDir,
  if (selfHosting) 'AGENT_SELF_HOSTING': '1',
};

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
}) async {
  final state = paths ?? StatePaths.forTopic(topic);
  // First, before any git, GitHub or agent: the OS frees these with the process.
  final locks = RunLock.acquireAll([
    state.runLock,
    machineLockPath ?? StatePaths.machineLock(),
  ]);
  try {
    return await _runChain(
      checkout,
      topic,
      chain,
      state,
      retryHalt: retry,
      gateOverride: gateOverride,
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
}) async {
  final supervisor = Supervisor();
  // Before anything runs git, a script or a compiler in the worktree.
  final ws = pinGitDir(
    Workspace(checkout.root, IoShell(supervisor: supervisor)),
  );
  final selfHosting = await selfHostingAtHead(ws, topic);
  final TrustedRoot root;
  try {
    root = await TrustedRoot.resolve(
      ws,
      selfHosting: selfHosting,
      env: Platform.environment,
    );
  } on RestartNeeded catch (e) {
    stderr.writeln('${e.reason}; restarting from the trusted root');
    return ChainRun.restartCode;
  }
  final changed = await Repo(
    ws,
    git: GitRepository(ws, InfraRetry()),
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
  final sdk = await resolveFlutterSdk(ws.shell);
  await requireSdkUnchanged(ws.shell, sdk);
  await requireGateSandbox(ws, sdk, launcher);
  await compileAgentctl(ws, paths, root: root);
  writeSettings(
    paths,
    await sandboxLayout(ws, sdk),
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
  final env = agentBaseEnv(sdk, common);
  final (board: config, :budgets, :ladder) = loadRunConfig(ws, root);
  // Everything sent to GitHub passes this; Repo.commit scans with the same set.
  final secrets = SecretSet.load(ws);
  final getIt = GetIt.instance;
  configureDependencies(getIt);
  final clock = getIt<Clock>();
  final status = StatusFile(
    paths.status,
    clock: clock,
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
        historyPath: StatePaths.history(),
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
