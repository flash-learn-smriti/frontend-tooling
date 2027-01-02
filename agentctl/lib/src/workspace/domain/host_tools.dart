import 'dart:io' show Platform;

import 'package:agentctl/src/core/failure_bridge.dart';
import 'package:agentctl/src/core/result.dart';
import 'package:agentctl/src/workspace/domain/file_store.dart';
import 'package:agentctl/src/workspace/domain/host_profile.dart';
import 'package:agentctl/src/workspace/domain/repo.dart';
import 'package:agentctl/src/workspace/domain/shell.dart';
import 'package:agentctl/src/workspace/domain/workspace.dart';
import 'package:path/path.dart' as p;

List<String> requiredTools() => <String>[
  'git',
  'claude',
  if (!Platform.isWindows) ...<String>['bwrap', 'socat'],
  'gh',
  'just',
  'jq',
  if (HostProfile.current.usesFlutter) 'flutter' else 'dart',
];

/// ponytail: The gate sandbox's fixed PATH holds only system dirs: the agent
/// sandbox hides `$HOME`, so a tool installed there is missing in both.
const List<String> sandboxPath = <String>['/usr/local/bin', '/usr/bin', '/bin'];

/// NixOS keeps its system tools in the system profile, not in /usr/bin. run.sh
/// ro-binds /run/current-system and appends this dir on NixOS (/etc/NIXOS).
const String nixosSystemBin = '/run/current-system/sw/bin';

/// [sandboxPath], plus the system profile and the nix store dirs of [path] (a
/// nix shell's tools) when [exists] sees /etc/NIXOS.
/// Keep in step with `sandbox_path` in sandbox/run.sh.
List<String> sandboxPathFor(
  bool Function(String path) exists, {
  String path = '',
}) => <String>[
  ...sandboxPath,
  if (exists('/etc/NIXOS')) ...<String>[
    nixosSystemBin,
    for (final String d in path.split(':'))
      if (d.startsWith('/nix/store/') && exists(d)) d,
  ],
];

/// The PATH run.sh inherits, or '' off NixOS, where [sandboxPathFor] ignores it.
Future<String> hostPath(Workspace ws) async {
  if (!ws.files.exists('/etc/NIXOS')) {
    return '';
  }
  final ProcResult r = await ws.run('printenv', <String>['PATH']);
  return r.ok ? r.stdout.trim() : '';
}

const List<String> sandboxTools = <String>['zsh', 'git', 'just'];

List<String> toolsOffSandboxPath(
  bool Function(String path) exists, {
  String path = '',
}) {
  final List<String> dirs = sandboxPathFor(exists, path: path);
  return <String>[
    for (final String t in sandboxTools)
      if (!dirs.any((String d) => exists('$d/$t'))) t,
  ];
}

Future<void> requireTools(Workspace ws) async {
  final List<String> missing = <String>[];
  for (final String t in requiredTools()) {
    final ProcResult found = Platform.isWindows
        ? await ws.run('where.exe', <String>[t])
        : await ws.run('zsh', <String>['-c', 'command -v $t']);
    if (!found.ok) {
      missing.add(t);
    }
  }
  if (missing.isNotEmpty) {
    throw GateError(
      'missing tools: ${missing.join(', ')}'
      '${missing.contains('gh') ? '\n  gh: install it (e.g. `mise use -g gh`), then `gh auth login`' : ''}',
    );
  }
  if (!Platform.isWindows) {
    await _requireSandboxTools(ws);
  }
  if (!(await ws.run('gh', <String>['auth', 'status'])).ok) {
    throw GateError('gh is not logged in: run `gh auth login`');
  }
}

Future<void> _requireSandboxTools(Workspace ws) async {
  final String path = await hostPath(ws);
  final List<String> off = toolsOffSandboxPath(ws.files.exists, path: path);
  if (off.isEmpty) {
    return;
  }
  final String dirs = sandboxPathFor(ws.files.exists, path: path).join(':');
  final String nix = ws.files.exists('/etc/NIXOS')
      ? ', or run inside nix-shell'
      : '';
  throw GateError(
    'not installed system-wide: ${off.join(', ')}. The sandboxes hide '
    '\$HOME and only search $dirs; install them there$nix.',
  );
}

Workspace pinGitDir(Workspace ws) {
  final String root = ws.files.resolveLinks(ws.root).orThrow();
  final String dotGit = p.join(root, '.git');
  final String? dir = gitDirOf(root, files: ws.files);
  if (dir == null) {
    throw GateError('$dotGit leads to no git dir');
  }
  if (ws.files.type(dotGit) == EntryType.file &&
      (dir == root || p.isWithin(root, dir))) {
    throw GateError(
      "$dotGit points inside the worktree ($dir); a worktree's git "
      "dir lives in the main checkout's",
    );
  }
  return Workspace(ws.root, ws.shell, gitDir: dir, files: ws.files);
}
