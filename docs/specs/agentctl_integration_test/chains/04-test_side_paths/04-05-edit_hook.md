---
id: 04-05
title: The edit hook treats integration_test as test code
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/hooks/pre_edit.sh
tests:
  - file: tool/agentctl/test/edit_hook_test.dart
    cases:
      - "the test-writer in red may write an integration_test helper (A11)"
      - "the implementer may not edit an integration_test helper (A11)"
      - "the test-writer in red-fix may edit an integration_test helper, as a test/ helper (A11)"
      - "the implementer of a refactor step may edit an integration_test helper (A11)"
passes_at_red: ["the implementer of a refactor step may edit an integration_test helper (A11)"]
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/edit_hook_test.dart"
forbid: []
commit: "feat(agentctl): the edit hook guards integration_test"
---
# 04-05 · Edit hook

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

Agents may write `integration_test/` exactly where they may write `test/` ([[specs/agentctl_integration_test/notes/a11_edit_hook|A11]]).

## Do

- `pre_edit.sh`: `*/integration_test/*` sets `is_test=1` beside `*/test/*|*_test.dart`, and the test-writer's `red`
  allow-list gains `*/integration_test/*`.
- Cases go in the `pre_edit.sh` group of `edit_hook_test.dart`, built exactly like its neighbours, on the path
  `apps/smriti/integration_test/harness/harness.dart`; the implementer case expects the deny text it gets for a test
  file today; the red-fix case expects the allow a `test/` helper gets.

## Don't

- Don't change the `tool/agentctl/*` self-hosting branch or any other role's rules.
