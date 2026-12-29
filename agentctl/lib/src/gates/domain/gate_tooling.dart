import 'dart:io' show Platform, stdout;

import 'package:agentctl/src/chain/domain/state_paths.dart';
import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/gates/domain/sandbox_launcher.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/state_file.dart';
import 'package:agentctl/src/workspace/domain/trusted_root.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

Future<void> requireGateSandbox(
  Workspace ws,
  String sdk,
  SandboxLauncher launcher,
) async {
  final ProcResult r = await launcher.run(
    <String>[
      if (HostProfile.current.usesFlutter) 'flutter' else 'dart',
      '--version',
    ],
    cwd: ws.root,
    env: <String, String>{'AGENT_SDK': sdk},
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

const String minBubblewrap = '0.11';

const List<String> trustedHooks = <String>[
  'session_start.sh',
  'pre_bash.sh',
  'pre_edit.sh',
  'pre_read.sh',
  'post_edit.sh',
];

Future<void> snapshotTooling(
  Workspace ws,
  StatePaths paths, {
  TrustedRoot? root,
}) async {
  final bool trusted = root != null && root.ref != null;
  final String dir = paths.toolingDir;
  ws.files.delete(dir, recursive: true).orThrow();
  ws.files.createDir(dir).orThrow();
  final List<String> written = <String>[];
  for (final String rel in _toolingRels(HostProfile.current)) {
    final String text = trusted
        ? root.read(rel)
        : await _committedToolingText(ws, rel);
    final String path = _snapshotPath(dir, rel);
    writeAtomic(path, text, files: ws.files);
    written.add(path);
  }
  await _chmodTooling(ws, written);
  if (trusted) {
    writeAtomic(
      p.join(paths.binDir, 'config.yaml'),
      root.read(HostProfile.current.agentctlPath('config.yaml')),
      files: ws.files,
    );
  }
}

List<String> _toolingRels(HostProfile host) => <String>[
  host.agentctlPath('sandbox/run.sh'),
  for (final String h in trustedHooks) host.agentctlPath('hooks/$h'),
];

String _snapshotPath(String dir, String rel) => p.join(dir, p.basename(rel));

Future<String> _committedToolingText(Workspace ws, String rel) async {
  if (p.isAbsolute(rel)) {
    return ws.files.read(rel).orThrow();
  }
  final ProcResult r = await ws.git(<String>['show', 'HEAD:$rel']);
  if (!r.ok) {
    throw GateError('git show HEAD:$rel failed: ${r.stderr}');
  }
  return r.stdout;
}

Future<void> _chmodTooling(Workspace ws, List<String> written) async {
  if (Platform.isWindows) {
    return;
  }
  final ProcResult r = await ws.shell.run('chmod', <String>[
    '0755',
    ...written,
  ]);
  if (!r.ok) {
    throw GateError('chmod of the tooling snapshot failed: ${r.stderr}');
  }
}

Future<void> compileAgentctl(
  Workspace ws,
  StatePaths paths, {
  TrustedRoot? root,
}) async {
  final String? ref = root?.ref;
  if (root != null && ref != null) {
    await _compileTrusted(ws, paths, root, ref);
    return;
  }
  final String hash = _sourcesHash(ws);
  final String stamp = '${paths.agentctlBin}.stamp';
  if (_stampMatches(ws.files, paths.agentctlBin, stamp, hash)) {
    return;
  }
  stdout.writeln('… compiling agentctl for the gate sandbox');
  final ProcResult r = await ws.run('dart', <String>[
    'compile',
    'exe',
    HostProfile.current.agentctlPath('bin/agentctl.dart'),
    '-o',
    paths.agentctlBin,
  ]);
  if (!r.ok) {
    throw GateError('dart compile exe failed:\n${r.output}');
  }
  writeAtomic(stamp, hash, files: ws.files);
}

String _sourcesHash(Workspace ws) =>
    _fnv1a(_sourcePaths(ws).map((String f) => ws.files.readBytes(f).orThrow()));

List<String> _sourcePaths(Workspace ws) {
  final List<FileEntry> entries = ws.files
      .list(ws.abs(HostProfile.current.agentctlPath('lib')), recursive: true)
      .orThrow();
  return <String>[
    ..._dartFiles(entries),
    ws.abs(HostProfile.current.agentctlPath('bin/agentctl.dart')),
  ]..sort();
}

List<String> _dartFiles(List<FileEntry> entries) => <String>[
  for (final FileEntry e in entries)
    if (e.type == EntryType.file && e.path.endsWith('.dart')) e.path,
];

String _fnv1a(Iterable<List<int>> contents) {
  int h = 0x811c9dc5;
  for (final List<int> bytes in contents) {
    for (final int b in bytes) {
      h = ((h ^ b) * 0x01000193) & 0xffffffff;
    }
  }
  return h.toRadixString(16);
}

bool _stampMatches(FileStore files, String bin, String stamp, String mark) =>
    files.exists(bin) &&
    files.exists(stamp) &&
    files.read(stamp).getOrElse((_) => '') == mark;

Future<void> _compileTrusted(
  Workspace ws,
  StatePaths paths,
  TrustedRoot root,
  String ref,
) async {
  final String stamp = '${paths.agentctlBin}.stamp';
  final String mark = 'trusted:$ref';
  final FileStore files = ws.files;
  if (_stampMatches(files, paths.agentctlBin, stamp, mark)) {
    return;
  }
  final String launcherSha = '${paths.trustedBin}.sha';
  if (files.exists(paths.trustedBin) &&
      files.exists(launcherSha) &&
      files.read(launcherSha).getOrElse((_) => '').trim() == ref) {
    final String tmp = '${paths.agentctlBin}.tmp';
    files.copy(paths.trustedBin, tmp).orThrow();
    files.rename(tmp, paths.agentctlBin).orThrow();
  } else {
    stdout.writeln('… compiling agentctl from the trusted root');
    final ProcResult r = await ws.shell.run('dart', <String>[
      'compile',
      'exe',
      HostProfile.current.agentctlPath('bin/agentctl.dart'),
      '-o',
      paths.agentctlBin,
    ], cwd: root.dir);
    if (!r.ok) {
      throw GateError('dart compile exe failed:\n${r.output}');
    }
  }
  writeAtomic(stamp, mark, files: files);
}
