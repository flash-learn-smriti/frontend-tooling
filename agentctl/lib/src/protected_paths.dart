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

/// Whether [path] is one of [protectedPaths] or inside one.
bool isProtectedPath(String path) =>
    protectedPaths.any((p) => path == p || path.startsWith('$p/'));
