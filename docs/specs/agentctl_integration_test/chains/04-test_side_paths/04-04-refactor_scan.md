---
id: 04-04
title: The refactor verdict counts integration_test cases and assertions
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/refactor_verdict.dart
tests:
  - file: tool/agentctl/test/gates/presentation/refactor_verdict_test.dart
    cases:
      - "a refactor that removes an integration case reports it in lost_cases (A13)"
      - "a refactor that drops an assertion from an integration file reports weakened_tests (A13)"
      - "a refactor runs only test/ files for failing_cases (A13)"
passes_at_red: ["a refactor runs only test/ files for failing_cases (A13)"]
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/refactor_verdict_test.dart test/gates/domain/refactor_cases_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): a refactor cannot lose an integration case"
---
# 04-04 · Refactor scan

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]]. · [[specs/agentctl_integration_test/notes/recording_shell|RecordingShell]]

## Goal

A refactor step can't drop an integration case or assertion unnoticed ([[specs/agentctl_integration_test/notes/a13_refactor_lost_case|A13]]).

## Do

- `refactor_verdict.dart` `refactorVerdict`: call `_sourcesAt` and `_sourcesNow` for `'integration_test'` as well as
  `'test'` and merge the maps before `lostCases` and `assertionTotal`.
- Keep the files handed to `runFlutterTests` to `test/` ones: filter `testsToRun`'s result with
  `!isIntegrationTest(f)`.
- Tests on the real-git `Fixture.create` of `test/_fixture.dart` (it seeds `packages/demo`), as `red_gate_test.dart` uses it, with `packages/demo/integration_test/a_test.dart` holding
  `testWidgets('desktop: a fresh install lands on Welcome (A1)', …)` with two `expect`s at the base; the worktree removes
  the case (first) or one `expect` (second). A `RecordingShell` answering `flutter test` with passing json lets the
  third case assert no recorded call names an `integration_test` path.

## Don't

- Don't change `refactor_cases.dart`.
