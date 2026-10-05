import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../result.dart';
import '../config.dart';
import '../shell.dart';
import '../workspace.dart';
import 'agent_settings.dart';
import 'board.dart';
import 'claude.dart';
import 'gate_override.dart';
import 'gate_runner.dart';
import 'github.dart';
import 'ledger.dart';
import 'locks.dart';
import 'paths.dart';
import 'repo.dart';
import 'retry.dart';
import 'roles.dart';
import 'run_chain.dart';
import 'sdk_manifest.dart';
import 'secrets.dart';
import 'state_file.dart';
import 'status.dart';
import 'supervisor.dart';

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
  final off = toolsOffSandboxPath((path) => File(path).existsSync());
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

/// Runs `flutter --version` in the gate sandbox ([runSh]), so a host where
/// bubblewrap can't create user namespaces (a hardened kernel,
/// `max_user_namespaces=0`) or can't overlay the SDK stops here.
Future<void> requireGateSandbox(Workspace ws, String sdk, String runSh) async {
  final r = await ws.shell.runWithEnv(
    'bash',
    [runSh, 'flutter', '--version'],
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
  final root = Directory(ws.root).resolveSymbolicLinksSync();
  final dotGit = File(p.join(root, '.git'));
  final dir = gitDirOf(root);
  if (dir == null) throw GateError('${dotGit.path} leads to no git dir');
  if (FileSystemEntity.isFileSync(dotGit.path) &&
      (dir == root || p.isWithin(root, dir))) {
    throw GateError(
      '${dotGit.path} points inside the worktree ($dir); a worktree\'s git '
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

/// Writes the gate sandbox script and [trustedHooks] as committed at HEAD
/// into [StatePaths.toolingDir]. HEAD is trusted: only the orchestrator
/// commits, and no phase's scope allows `tool/`.
Future<void> snapshotTooling(Workspace ws, StatePaths paths) async {
  final dir = Directory(paths.toolingDir);
  if (dir.existsSync()) dir.deleteSync(recursive: true);
  dir.createSync(recursive: true);
  final written = <String>[];
  for (final rel in [
    'tool/agentctl/sandbox/run.sh',
    for (final h in trustedHooks) 'tool/agentctl/hooks/$h',
  ]) {
    final r = await ws.git(['show', 'HEAD:$rel']);
    if (!r.ok) throw GateError('git show HEAD:$rel failed: ${r.stderr}');
    final path = p.join(dir.path, p.basename(rel));
    writeAtomic(path, r.stdout);
    written.add(path);
  }
  final r = await ws.shell.run('chmod', ['0755', ...written]);
  if (!r.ok) {
    throw GateError('chmod of the tooling snapshot failed: ${r.stderr}');
  }
}

/// Compiles agentctl for gates and hooks, once per source change.
Future<void> compileAgentctl(Workspace ws, StatePaths paths) async {
  final sources = [
    for (final e in Directory(
      ws.abs('tool/agentctl/lib'),
    ).listSync(recursive: true))
      if (e is File && e.path.endsWith('.dart')) e,
    File(ws.abs('tool/agentctl/bin/agentctl.dart')),
  ]..sort((a, b) => a.path.compareTo(b.path));
  var h = 0x811c9dc5;
  for (final f in sources) {
    for (final b in f.readAsBytesSync()) {
      h = ((h ^ b) * 0x01000193) & 0xffffffff;
    }
  }
  final hash = h.toRadixString(16);
  final stamp = File('${paths.agentctlBin}.stamp');
  if (File(paths.agentctlBin).existsSync() &&
      stamp.existsSync() &&
      stamp.readAsStringSync() == hash) {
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
  writeAtomic(stamp.path, hash);
}

Future<SandboxLayout> sandboxLayout(Workspace ws, String sdk) async {
  final common = (await ws.git(['rev-parse', '--git-common-dir'])).stdout
      .trim();
  final uid = int.parse(
    (await Process.run('id', ['-u'])).stdout.toString().trim(),
  );
  final tmp = Directory('/tmp');
  final tmpNames = tmp.existsSync()
      ? [for (final e in tmp.listSync()) p.basename(e.path)]
      : <String>[];
  final sysctl = File('/proc/sys/kernel/apparmor_restrict_unprivileged_userns');
  return SandboxLayout(
    worktree: ws.root,
    gitCommonDir: Directory(p.isAbsolute(common) ? common : ws.abs(common))
        .resolveSymbolicLinksSync(),
    sdk: sdk,
    home: Platform.environment['HOME']!,
    hostSockets: [
      for (final path in hostSocketCandidates(uid, tmpNames))
        if (FileSystemEntity.typeSync(path, followLinks: false) !=
            FileSystemEntityType.notFound)
          path,
    ],
    allowAllUnixSockets: needsUnixSocketWorkaround(
      sysctl.existsSync() ? sysctl.readAsStringSync() : null,
    ),
    sdkEntries: listSdkEntries(sdk),
  );
}

/// Writes one settings file per role; they live outside the worktree so no
/// agent can loosen the next agent's sandbox.
void writeSettings(StatePaths paths, SandboxLayout layout) {
  for (final r in roles.values) {
    writeAtomic(
      paths.settings(r.name),
      const JsonEncoder.withIndent('  ')
          .convert(agentSettings(layout, r, tooling: paths.toolingDir)),
    );
  }
}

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
  final changed = await Repo(ws).protectedChanges();
  if (changed.isNotEmpty) {
    throw GateError(
      'protected paths differ from HEAD: ${changed.take(10).join(', ')}\n'
      'Agents and gates cannot write them. Inspect the change, then commit '
      'it with an "Agent-Phase: human" trailer or discard it.',
    );
  }
  paths.ensure();
  await snapshotTooling(ws, paths);
  await requireTools(ws);
  final sdk = await resolveFlutterSdk(ws.shell);
  await requireSdkUnchanged(ws.shell, sdk);
  await requireGateSandbox(ws, sdk, paths.runSh);
  await compileAgentctl(ws, paths);
  writeSettings(paths, await sandboxLayout(ws, sdk));

  final common = {
    'AGENT_TOPIC': topic,
    'AGENT_CHAIN': chain.toString().padLeft(2, '0'),
    'AGENT_WT': ws.root,
    'AGENT_STATE_DIR': paths.dir,
    'AGENT_SDK': sdk,
    'AGENT_BIN': paths.agentctlBin,
    'AGENT_BIN_DIR': paths.binDir,
    'AGENT_TOOLING': paths.toolingDir,
  };
  final env = agentBaseEnv(sdk, common);
  final config = AgentctlConfig.load(ws);
  // Everything sent to GitHub passes this; Repo.commit scans with the same set.
  final secrets = SecretSet.load(ws);
  final budgets = Budgets.load(ws);
  final ladder = LadderConfig.load(ws);
  final status = StatusFile(
    paths.status,
    onWrite: () => InProgress.refresh(paths.inProgress, DateTime.now()),
  );
  final tag = chain.toString().padLeft(2, '0');
  final ledger = Ledger(paths.ledger(tag));
  // gh retries an outage the same way ChainRun's git and pub get do.
  final retry = InfraRetry(
    budget: budgets.infraRetry,
    log: stdout.writeln,
    record: ledger.append,
  );
  final run = ChainRun(
    ws: ws,
    topic: topic,
    chainNumber: chain,
    paths: paths,
    github: RedactingGitHub(
      GhCli(ws.shell, ws.root, retry: retry),
      secrets,
      ledger,
    ),
    secrets: secrets,
    board: config == null
        ? null
        : GhBoard(ws.shell, ws.root, config.board, retry: retry),
    runner: ClaudeCli(
      worktree: ws.root,
      baseEnv: env,
      transcriptPath: paths.log,
      log: stdout.writeln,
      idleLimit: budgets.agentIdle,
      maxLimit: budgets.agentMax,
      supervisor: supervisor,
      onActivity: status.touch,
    ),
    gates: SandboxedGates(
      ws,
      runSh: paths.runSh,
      bin: paths.agentctlBin,
      env: {...common, 'AGENT_CACHE_DIR': paths.gateCacheDir},
      budgets: budgets,
    ),
    sdk: sdk,
    log: stdout.writeln,
    budgets: budgets,
    ladderConfig: ladder,
    status: status,
    supervisor: supervisor,
    retry: retryHalt,
    gateOverride: gateOverride,
  );
  return runInterruptible(
    supervisor: supervisor,
    body: run.run,
    onInterrupt: run.recordInterrupt,
  );
}
