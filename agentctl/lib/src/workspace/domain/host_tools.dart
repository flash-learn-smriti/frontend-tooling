import 'package:path/path.dart' as p;

import '../../core/failure_bridge.dart';
import '../../orchestrator/repo.dart';
import '../../result.dart';
import '../../workspace.dart';
import 'file_store.dart';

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
