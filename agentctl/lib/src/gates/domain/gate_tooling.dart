import 'dart:io' show stdout;

import 'package:path/path.dart' as p;

import '../../chain/domain/state_paths.dart';
import '../../core/failure_bridge.dart';
import '../../core/result.dart';
import '../../workspace/domain/file_store.dart';
import '../../workspace/domain/shell.dart';
import '../../workspace/domain/state_file.dart';
import '../../workspace/domain/trusted_root.dart';
import '../../workspace/domain/workspace.dart';
import 'sandbox_launcher.dart';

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
