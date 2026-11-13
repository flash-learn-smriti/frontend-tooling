/// Worktree paths no agent or gate may write: the workflow's own tooling, the
/// plan, the docs agents are steered by, analyzer and workspace configuration.
/// `sandbox/run.sh` mounts the same list read-only, and the orchestrator
/// halts when one differs from HEAD (`Repo.protectedChanges`).
const protectedPaths = [
  'tool',
  '.claude',
  '.github',
  'docs',
  'justfile',
  'CLAUDE.md',
  'AGENTS.md',
  'melos.yaml',
  'analysis_options.yaml',
  'pubspec.yaml',
];

/// Under self hosting the one `tool/` entry an agent may write; its analyzer
/// config stays protected.
const _selfHostedDir = 'tool/agentctl';
const _selfHostedLocked = 'tool/agentctl/analysis_options.yaml';

/// Whether [path] is one of [protectedPaths] or inside one. With
/// [selfHosting], `tool/agentctl` is open except its analyzer config.
bool isProtectedPath(String path, {bool selfHosting = false}) {
  if (selfHosting &&
      path.startsWith('$_selfHostedDir/') &&
      path != _selfHostedLocked) {
    return false;
  }
  return protectedPaths.any((p) => path == p || path.startsWith('$p/'));
}
