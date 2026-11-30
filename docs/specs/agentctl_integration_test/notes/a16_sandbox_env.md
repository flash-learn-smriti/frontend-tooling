---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A16
---
# A16 · The gate sandbox gives XDG_RUNTIME_DIR

Given `tool/agentctl/sandbox/run.sh`, then it creates `/run/user/<uid>` with mode 0700 on its `/run` tmpfs and sets `XDG_RUNTIME_DIR` to it after `--clearenv`; it still sets `HOME`, and the worktree stays bound read-write, so `apps/smriti/build` and every `.dart_tool` under it are writable.

## Decisions

[[specs/agentctl_integration_test/notes/d12_runtime_dir|D12]]
