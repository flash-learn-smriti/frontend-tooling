---
id: 01-23
title: "quick gate covers agentctl"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D13]
read: ["tool/agentctl/lib/src/commands/orchestrator_gates.dart"]
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
tests:
  - file: tool/agentctl/test/quick_gate_test.dart
    cases:
      - "quick analyzes tool/agentctl and tests its touched test files when it changed (A20)"
      - "quick reports an analyzer error in tool/agentctl when only its lib changed (A20)"
      - "(guard) quick still tests a whole Flutter package that changed (A28)"
passes_at_red: ["(guard) quick still tests a whole Flutter package that changed (A28)"]
exemplar: tool/agentctl/test/workspace_gate_test.dart
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/quick_gate_test.dart"]
forbid: []
commit: "feat(agentctl): quick gate covers agentctl"
---
# 01-23 · quick gate covers agentctl

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Goal

The quick gate stops skipping `tool/agentctl` and follows the [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Do

- Remove `.where((d) => d != 'tool/agentctl')`.
- `_analyzeAndTest`: for a non-Flutter dir run only the test files changed since `since`.

## Don't

- Don't change the Flutter path.
