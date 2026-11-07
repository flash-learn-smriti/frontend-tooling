---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D5
---
# D5 · what core may import

`core/di/` is the composition root and may import any area; `core/cli/` may import areas' `domain/` only; every other `core/` file imports no area. `GateError`/`GateResult`, `InfraFailure` and `dart_source` move into `core/`, `writeReport` into `core/cli/`. 01-01 changes `importIssues` first. (user; the file homes: planner)
