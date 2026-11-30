---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D12
---
# D12 · run.sh provides XDG_RUNTIME_DIR

`run.sh` adds `--perms 0700 --dir /run/user/<uid>` on its `/run` tmpfs and `--setenv XDG_RUNTIME_DIR` to it. `HOME` is already set and the worktree (with `build/` and `.dart_tool`) is already bound read-write, so those are pinned by tests, not changed. (user: no objection)
