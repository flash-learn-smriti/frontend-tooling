---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A9
---
# A9 · worktrees, common dir, config

Given a fixture repository `main` with a linked worktree `wt` added by `git worktree add`, when
the `GitRepository` of `wt` is asked:

- `mainWorktree()` → `Right(<main's path>)`, the first `worktree` entry of
  `git worktree list --porcelain`.
- `commonDir()` → `Right` of `git rev-parse --git-common-dir`, trimmed: `main`'s `.git`.
- `configValue('core.worktree')` → `Right(null)` while unset; after
  `git config core.worktree /x` → `Right('/x')`.

## Decisions

D10.
