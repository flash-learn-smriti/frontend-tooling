---
id: 01-04
title: "plan-check: agentctl files and tdd: refactor"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D9, D16, D17]
read: ["tool/agentctl/lib/src/commands/plan_check.dart", "tool/agentctl/lib/src/spec.dart"]
files:
  - tool/agentctl/lib/src/commands/plan_check.dart
  - tool/agentctl/lib/src/spec.dart
tests:
  - file: tool/agentctl/test/plan_format2_test.dart
    cases:
      - "a tool/agentctl step may list tool/agentctl/config.yaml and prompts in files (A14)"
      - "a tool/agentctl step may not list a test file or a generated file in files"
      - "a refactor step with no tests and one lib file passes in a Flutter package (A23)"
      - "a refactor step with tests is rejected (A23)"
      - "a refactor step with stubs, goldens or passes_at_red is rejected naming each (A23)"
      - "a refactor step with four files is rejected (A23)"
passes_at_red: ["a tool/agentctl step may not list a test file or a generated file in files", "a refactor step with four files is rejected (A23)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/plan_format2_test.dart"]
forbid: []
commit: "feat(agentctl): plan-check knows tdd refactor and agentctl files"
---
# 01-04 · plan-check: agentctl files and tdd: refactor

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

## Goal

plan-check accepts [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]] steps by its rules and lets a `tool/agentctl` step list non-`lib/` files.

## Do

- `spec.dart`: `tddModes` gains `refactor`.
- `sizeIssues` `files:`: for `tool/agentctl`, any path under it not under `test/`, not generated (`isGenerated`), not `pubspec.yaml`/`analysis_options.yaml`; other packages keep `<pkg>/lib/`.
- `refactor`: exempt from the "needs at least one tests entry" rule (`plan_check.dart:240`); no `stubs:`, `goldens:` or `passes_at_red:`; 1–3 `files:`.
- One problem per violated key: `tdd: refactor cannot declare <key>`.

## Don't

- Don't tie `refactor` to the flag (D16).
- Don't relax the 3-file limit for refactor.
