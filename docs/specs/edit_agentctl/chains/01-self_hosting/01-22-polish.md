---
id: 01-22
title: "polish tests named and touched files"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D13, D15]
read: ["tool/agentctl/lib/src/commands/polish.dart"]
files:
  - tool/agentctl/lib/src/commands/polish.dart
  - tool/agentctl/lib/src/step_context.dart
stubs: |
  // tool/agentctl/lib/src/step_context.dart, on StepContext
  Future<List<String>> touchedTests(String dir);
tests:
  - file: tool/agentctl/test/polish_test.dart
    cases:
      - "polish verify in tool/agentctl runs only the named and touched test files (A19)"
      - "polish verify in tool/agentctl fails on an analyzer info (A19)"
      - "(guard) polish verify in a Flutter package still runs the whole package (A28)"
      - "polish skips the import-boundary script for tool/agentctl"
passes_at_red: ["(guard) polish verify in a Flutter package still runs the whole package (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/polish_test.dart"]
forbid: []
commit: "feat(agentctl): polish runs agentctl's touched tests"
---
# 01-22 · polish tests named and touched files

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Goal

Polish follows the [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]]: scoped tests, infos fatal.

## Do

- `StepContext.touchedTests(dir)`: `*_test.dart` under `<dir>/test/` changed since `base()` and present, plus the step's `tests:` files there, sorted.
- `polishVerify`: for a non-Flutter dir run `touchedTests` (none → no run); Flutter dirs unchanged.
- `_lint`: `INFO` lines are problems for a non-Flutter dir; `check_import_boundaries.sh` only for dirs under `packages/` or `apps/` (D15).

## Don't

- Don't run the whole agentctl suite at polish.
