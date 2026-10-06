---
id: 01-03
title: "plan-check: agentctl steps need the flag; whole-suite verify"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D10]
read: ["tool/agentctl/lib/src/commands/plan_check.dart"]
files:
  - tool/agentctl/lib/src/commands/plan_check.dart
tests:
  - file: tool/agentctl/test/plan_format2_test.dart
    cases:
      - "an agent step on tool/agentctl passes when the spec is self-hosting (A1)"
      - "an agent step on tool/agentctl fails without the flag naming self_hosting (A2)"
      - "a human step on tool/agentctl passes without the flag (A2)"
      - "verify cd tool/agentctl && dart test with no test file is rejected (A22)"
      - "verify just agentctl-test is rejected for an agent step (A22)"
      - "verify cd tool/agentctl && dart test test/x_test.dart passes (A22)"
passes_at_red: ["an agent step on tool/agentctl passes when the spec is self-hosting (A1)", "a human step on tool/agentctl passes without the flag (A2)", "verify cd tool/agentctl && dart test test/x_test.dart passes (A22)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/plan_format2_test.dart"]
forbid: []
commit: "feat(agentctl): plan-check guards agentctl agent steps"
---
# 01-03 · plan-check: agentctl steps need the flag; whole-suite verify

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

plan-check admits agent steps on `tool/agentctl` only for a [[specs/edit_agentctl/notes/self_hosting|self hosting]] spec, with test-file-scoped `verify:`.

## Do

- `sizeIssues`: `step.packages` contains `tool/agentctl` and `!plan.selfHosting` → `'tool/agentctl needs self_hosting: true in requirements.md'`.
- `_runsWholeTree`: also true for `dart test` whose arguments name no `_test.dart` path (value options as for `flutter test`), and for `just agentctl-test`.
- Keep the whole-tree message text unchanged.

## Don't

- Don't reject `tool/agentctl` in `stepIssues`: human steps keep it without the flag.
- Don't treat `dart test` with a directory argument as scoped.
