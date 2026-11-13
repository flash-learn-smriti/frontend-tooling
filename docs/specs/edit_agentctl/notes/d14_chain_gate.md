---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D14
---
# D14 · Chain gate

When the chain changed `tool/agentctl`: `dart analyze --fatal-infos` and the full `dart test` there once (about 9 min; within the workspace gate's budget). Under the flag a failure gets the per-package fixer; without it (a human's change) the failure halts. Diff coverage stays `packages/` and `apps/` (A21).
