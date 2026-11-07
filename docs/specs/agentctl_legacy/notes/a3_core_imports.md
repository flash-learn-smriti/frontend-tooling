---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A3
---
# A3 · what core may import

Given these sources, when `importIssues` runs:

- `lib/src/core/di/root.dart` importing `../../chain/presentation/chain_run.dart` (line 1) and
  `../../workspace/data/io_shell.dart` (line 2): no issue.
- `lib/src/core/cli/base.dart` importing `../../workspace/domain/workspace.dart`: no issue.
- `lib/src/core/cli/base.dart` importing `../../workspace/data/io_shell.dart` on line 1: one issue,
  `lib/src/core/cli/base.dart:1: core/cli imports an area's non-domain file lib/src/workspace/data/io_shell.dart`.
- `lib/src/core/failure_bridge.dart` importing `../plan/domain/a.dart` on line 1: one issue,
  `lib/src/core/failure_bridge.dart:1: core imports area file lib/src/plan/domain/a.dart` (today's text).

## Decisions

D5.
