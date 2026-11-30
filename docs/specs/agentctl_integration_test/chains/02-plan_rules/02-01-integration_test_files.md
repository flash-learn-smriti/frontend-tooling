---
id: 02-01
title: plan-check accepts integration_test files in tests
packages: [tool/agentctl]
tdd: strict
version: 0.96.0
decisions: [D6]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/test_paths.dart
  - tool/agentctl/lib/src/plan/domain/step_rules.dart
stubs: |
  // lib/src/workspace/domain/test_paths.dart
  const testDirs = ['test', 'integration_test'];
  bool isIntegrationTest(String path) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/integration_test_rules_test.dart
    cases:
      - "accepts an integration_test file on a package with a linux runner (A1)"
      - "rejects an integration_test file on a package without a linux runner (A2)"
      - "rejects an integration_test file that is not *_test.dart (A2)"
      - "still rejects a test file outside test/ and integration_test/"
      - "isIntegrationTest holds only for *_test.dart files under an integration_test segment"
passes_at_red: ["still rejects a test file outside test/ and integration_test/"]
exemplar: tool/agentctl/test/plan/domain/note_id_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/integration_test_rules_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check accepts integration_test files"
---
# 02-01 · Integration test files

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]]. · [[specs/agentctl_integration_test/notes/memory_file_store|MemoryFileStore]]

## Goal

A step may list `<pkg>/integration_test/**/*_test.dart` in `tests:` when `<pkg>` has a Linux runner
([[specs/agentctl_integration_test/notes/a1_integration_test_file|A1]], [[specs/agentctl_integration_test/notes/a2_integration_test_rejects|A2]]).

## Do

- Create `test_paths.dart` with `testDirs` and `isIntegrationTest` as the test-side paths note says; `isIntegrationTest`
  is true for `integration_test/flows/b_test.dart` and `apps/smriti/integration_test/flows/b_test.dart`, false for
  `apps/smriti/integration_test/harness/harness.dart`, `apps/smriti/test/a_test.dart` and `my_integration_test/a_test.dart`.
- `step_rules.dart` (the `tests[].file` check, today "is not under a listed package's test/"): accept a file under
  `$d/test/` or `$d/integration_test/`; for an integration file whose `$d/linux/CMakeLists.txt` doesn't exist
  (`ws.exists`, which takes a root-relative path), add exactly `test file <file> needs a package with a linux/ runner`.
- Each rejection case asserts the file's issues equal exactly the one message (the old "is not under a listed package's
  test/" must be gone). Tests build their workspace with `MemoryFileStore` as the exemplar does: `apps/smriti/pubspec.yaml` (Flutter) plus
  `apps/smriti/linux/CMakeLists.txt`, and `packages/design/pubspec.yaml` without one. Messages are matched exactly as in
  [[specs/agentctl_integration_test/notes/a2_integration_test_rejects|A2]].
- The `isIntegrationTest` case is a plain `test` looping over 200 inputs from `Random(7)` (`dart:math`; agentctl has no `fuzzProperty`, its AGENTS.md rule 3) over generated path
  segments joined with `/`, plus the five literal examples above.

## Don't

- Don't change the verify or case-count rules; 02-02 and 02-03 do.
- Don't make `goldens:` or `bench:` accept `integration_test/`.
