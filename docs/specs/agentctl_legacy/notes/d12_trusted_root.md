---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D12
---
# D12 · the trusted root's git

`TrustedRoot.resolve` takes a `GitFor`: `mergeBase` on the worktree, `head()` and `dirty()` on a repository of the trusted dir (no pinned git dir, as `-C <dir>` had none). Its error texts keep their prefixes; the detail lines now come from the Left's message or the dirty paths, and dirt only under gate-ignored paths (`.agent/`, `coverage/`) no longer counts. *(planner)*
