---
id: 04-03
title: forbid_tests scans integration_test
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/check_gate.dart
tests:
  - file: tool/agentctl/test/gates/presentation/check_forbid_test.dart
    cases:
      - "forbid_tests matches a line added under integration_test (A12)"
      - "forbid alone ignores a line added under integration_test (A12)"
      - "forbid_tests still matches a line added under test"
passes_at_red:
  - "forbid alone ignores a line added under integration_test (A12)"
  - "forbid_tests still matches a line added under test"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/check_forbid_test.dart test/check_gate_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): forbid_tests covers integration_test"
---
# 04-03 · forbid_tests

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

A `forbid_tests:` pattern holds in `integration_test/` too ([[specs/agentctl_integration_test/notes/a12_forbid_tests|A12]]).

## Do

- `check_gate.dart`: when `step.forbidTests` is non-empty, add `await _addedIn(ctx, base, 'integration_test')` to the
  lines it scans with `inLib` and `inTests`; `forbid:` and `forbid_global:` keep scanning `inLib` only.
- Tests on the real-git `Fixture.create` of `test/_fixture.dart` (it seeds `packages/demo`), as `red_gate_test.dart` uses it: a step with `forbid_tests: ['pumpAndSettle\\(']` (or `forbid:`
  for the second case) whose agent commit adds `await tester.pumpAndSettle();` to
  `packages/demo/integration_test/a_test.dart`; run the check gate as `check_gate_test.dart`'s `forbid` group does and assert
  the `forbidden` entry names the pattern.

## Don't

- Don't widen `forbid:` to test code.
