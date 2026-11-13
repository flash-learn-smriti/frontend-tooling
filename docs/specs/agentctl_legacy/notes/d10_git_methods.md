---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D10
---
# D10 · the git methods

The raw `ws.git` calls of `gate_cache`, `spec`, `trusted_root`, `native_assets`, `deps`, `docs_check`, `Workspace.discover`, plus `agent_env`, `package_baselines` and `plan_check`, go through eight new methods of [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]]. `entry.dart` has no raw call of its own; its `GitRepository` constructions move with it. (user: the list; planner: the signatures)
