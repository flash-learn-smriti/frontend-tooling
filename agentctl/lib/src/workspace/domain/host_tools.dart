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

/// [sandboxPath] plus the NixOS system profile when [exists] sees /etc/NIXOS.
/// Keep in step with `sandbox_path` in sandbox/run.sh.
List<String> sandboxPathFor(bool Function(String path) exists) => <String>[
  ...sandboxPath,
  if (exists('/etc/NIXOS')) nixosSystemBin,
];

const List<String> sandboxTools = <String>['zsh', 'git', 'just'];

List<String> toolsOffSandboxPath(bool Function(String path) exists) {
  final List<String> dirs = sandboxPathFor(exists);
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
  final List<String> off = Platform.isWindows
      ? const <String>[]
      : toolsOffSandboxPath(ws.files.exists);
  if (off.isNotEmpty) {
    throw GateError(
      'not installed system-wide: ${off.join(', ')}. The sandboxes hide '
      '\$HOME and only search ${sandboxPathFor(ws.files.exists).join(':')}; install them there.',
    );
  }
  if (!(await ws.run('gh', <String>['auth', 'status'])).ok) {
    throw GateError('gh is not logged in: run `gh auth login`');
  }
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
