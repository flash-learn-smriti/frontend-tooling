---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A24
---
# A24 · Given n is blocked by open

Given #n is blocked by open #m, when `feature-start ISSUE=n` runs, then it refuses, lists #m and creates no worktree; with `FORCE=1` it proceeds and records "forced past #m" in the requirements metadata.
