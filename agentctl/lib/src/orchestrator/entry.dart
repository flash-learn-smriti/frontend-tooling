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
import 'gate_runner.dart';
import 'github.dart';
import 'paths.dart';
import 'roles.dart';
import 'run_chain.dart';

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

/// Runs `true` in the gate sandbox, so a host where bubblewrap can't create
/// user namespaces (a hardened kernel, `max_user_namespaces=0`) stops here.
Future<void> requireGateSandbox(Workspace ws, String sdk) async {
  final r = await ws.shell.runWithEnv(
    'bash',
    ['tool/agentctl/sandbox/run.sh', 'true'],
    cwd: ws.root,
    env: {'AGENT_SDK': sdk},
  );
  if (!r.ok) {
    throw GateError(
      'the gate sandbox (bubblewrap) does not run on this host; unprivileged '
      'user namespaces must be enabled:\n${tail(r.output, 10)}',
    );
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
  stamp.writeAsStringSync(hash);
}

Future<SandboxLayout> sandboxLayout(Workspace ws, String sdk) async {
  final common = (await ws.run('git', [
    'rev-parse',
    '--git-common-dir',
  ])).stdout.trim();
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
  );
}

/// Writes one settings file per role; they live outside the worktree so no
/// agent can loosen the next agent's sandbox.
void writeSettings(StatePaths paths, SandboxLayout layout) {
  for (final r in roles.values) {
    File(paths.settings(r.name))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(agentSettings(layout, r)),
      );
  }
}

Future<int> runChainCommand(Workspace ws, String topic, int chain) async {
  await requireTools(ws);
  final sdk = await resolveFlutterSdk(ws.shell);
  await requireGateSandbox(ws, sdk);
  final paths = StatePaths.forTopic(topic)..ensure();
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
  };
  final env = {
    for (final e in Platform.environment.entries)
      if (_passThrough(e.key)) e.key: e.value,
    'PATH': '$sdk/bin:${Platform.environment['PATH']}',
    ...common,
  };
  final config = AgentctlConfig.load(ws);
  final run = ChainRun(
    ws: ws,
    topic: topic,
    chainNumber: chain,
    paths: paths,
    github: GhCli(ws.shell, ws.root),
    board: config == null ? null : GhBoard(ws.shell, ws.root, config.board),
    runner: ClaudeCli(
      worktree: ws.root,
      baseEnv: env,
      transcriptPath: paths.log,
      log: stdout.writeln,
    ),
    gates: SandboxedGates(ws, bin: paths.agentctlBin, env: common),
    sdk: sdk,
    log: stdout.writeln,
  );
  return run.run();
}
