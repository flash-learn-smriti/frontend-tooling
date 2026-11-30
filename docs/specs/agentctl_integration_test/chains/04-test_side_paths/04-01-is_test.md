---
id: 04-01
title: Change.isTest covers integration_test, so characterize ignores its helpers
packages: [tool/agentctl]
tdd: strict
version: 0.98.0
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/entities/git_entities.dart
tests:
  - file: tool/agentctl/test/gates/presentation/integration_test_changes_test.dart
    cases:
      - "Change.isTest holds for files under integration_test (A8)"
      - "a characterize step that added integration_test and test/harness helpers passes red (A8)"
      - "a characterize step that also changed lib/main.dart fails with lib file(s) changed (A8)"
      - "green reports an implementer edit to an integration_test helper as a test change (A10)"
passes_at_red: ["a characterize step that also changed lib/main.dart fails with lib file(s) changed (A8)"]
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/integration_test_changes_test.dart test/gates/presentation/red_gate_test.dart test/gates/presentation/green_gate_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): integration_test files are test changes"
---
# 04-01 · isTest

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

Every `Change.isTest` caller (red's `lib/` scan, green's test-change checks, the green commit scope) treats
`integration_test/` as test code ([[specs/agentctl_integration_test/notes/a8_characterize_helpers|A8]]).

## Do

- `git_entities.dart`: `isTest` is true for a path containing `/test/` or `/integration_test/`, or starting with
  `test/` or `integration_test/`.
- New test file on the real-git `Fixture.create` of `test/_fixture.dart` (it seeds `packages/demo`), as `red_gate_test.dart` uses it. Red cases: a characterize step whose `FlutterShell` (with the `suitePath` 03-06 added,
  `integration_test/a_test.dart`) passes every planned case of `packages/demo/integration_test/a_test.dart`, with
  changes since base adding `packages/demo/integration_test/harness/harness.dart` and
  `packages/demo/test/harness/fake_backend.dart`; the third adds `packages/demo/lib/demo.dart` too, and expects
  `characterize: lib file(s) changed`.
- Green case: after the red commit, an uncommitted edit to `packages/demo/integration_test/harness/harness.dart` makes
  green report it the way `green_gate_test.dart` asserts a test change.
- The display in these tests is a fake that starts (as in 03-06).

## Don't

- Don't touch the freeze snapshot or `forbid_tests`; 04-02 and 04-03 do.
