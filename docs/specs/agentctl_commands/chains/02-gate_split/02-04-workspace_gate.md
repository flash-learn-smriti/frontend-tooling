---
id: 02-04
title: "The chain gate"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D20, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/workspace_gate.dart
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace_gate_test.dart test/gate_cache_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the chain gate into gates/presentation"
---
# 02-04 · The chain gate

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]].

## Goal

`workspaceGate` lives in `gates/presentation/workspace_gate.dart`, and `orchestrator_gates.dart` is under the cap and off the allowlist (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/gates/presentation/workspace_gate.dart`: `coverageThreshold`, `testPackages`, `workspaceGate`, `_agentctlSuite`, `_failureReport`, moved unchanged, plus its own `const _agentctlDir = 'tool/agentctl';` (the check gate keeps its copy).
- `lib/src/commands/orchestrator_gates.dart`: delete them and any import only they used; with the refactor verdict gone (02-03) it ends at about 280 lines.
- `lib/src/core/layout/line_cap.dart`: delete the `'lib/src/commands/orchestrator_gates.dart'` entry of `lineCapAllowlist`.
- Repoint the `workspaceGate` import in `lib/agentctl.dart` (import-only) and in the tests (`workspace_gate_test.dart`, `gate_cache_test.dart`).

## Don't

- Don't change the chain gate's `data` keys (`checks`, `base`, `diff_coverage`, `packages_run`, `cached`, `uncovered`, `failing_packages`) or the cache logic.
- Don't edit `lib/agentctl.dart` beyond its import lines.
