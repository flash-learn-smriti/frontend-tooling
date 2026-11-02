---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D27
---
# D27 · failures that predate the chain

When the chain gate's tests fail and `AGENT_CACHE_DIR` is set, the failing packages' failing test files run again at the chain base, in a tree extracted with `git archive` beside the gate cache, holding copies of the workspace's package config and each member's `workspace_ref.json`, removed afterwards. The gate runs in a sandbox that mounts the git directory read-only, so `git worktree` can't work there; the extract only reads objects, and the gate command reaches it through the `BaseTests` interface. A failing test that also fails there, by name and file below the package, moves to `failing_at_base` and no longer fails the `test` check. A base run that doesn't compile subtracts nothing, so a dependency added by the chain leaves the gate as strict as today. Nothing runs at base when nothing fails. *(planner: the mechanism)* (user: the rule)
