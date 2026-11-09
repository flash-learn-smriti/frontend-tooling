---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D8
---
# D8 · Write paths

Under the flag, for `tool/agentctl` only: agent settings `denyWrite` and Edit/Write denies list every `tool/` entry but `agentctl`; `pre_edit.sh` allows it; `run.sh` binds it read-write; `Repo.protectedChanges` and the startup check exclude it; `StepContext.agentChanges` keeps it (tracked and untracked); `inAnyPackage` includes it (A8, A10–A13). Hooks and `run.sh` in the worktree become data: they execute from the snapshot. *(planner)*
