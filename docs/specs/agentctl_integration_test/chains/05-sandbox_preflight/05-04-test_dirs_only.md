---
id: 05-04
title: The workspace gate and coverage keep test/ only
packages: [tool/agentctl]
tdd: characterize
decisions: [D17]
read: []
files: []
tests:
  - file: tool/agentctl/test/gates/domain/workspace_test_dirs_test.dart
    cases:
      - "runPackageTests names no file, so integration_test stays out of the workspace gate (A18)"
      - "runPackageTests with coverage names no integration_test path (A18)"
verify:
  - "cd tool/agentctl && dart test test/gates/domain/workspace_test_dirs_test.dart"
commit: "test(agentctl): pin the workspace gate to test/"
---
# 05-04 · Test dirs only

Part of [[specs/agentctl_integration_test/plan|plan]]. · [[specs/agentctl_integration_test/notes/recording_shell|RecordingShell]] · [[specs/agentctl_integration_test/notes/memory_file_store|MemoryFileStore]]

## Goal

Pin that workspace-wide runs and coverage stay on `test/` ([[specs/agentctl_integration_test/notes/a18_test_dirs_only|A18]], [[specs/agentctl_integration_test/notes/d17_out_of_scope|D17]]).

## Do

- New test file, `RecordingShell` as in `flutter_tests_test.dart`'s `runPackageTests` cases, a `MemoryFileStore` holding
  `apps/demo/pubspec.yaml` (Flutter), `apps/demo/test/a_test.dart` and `apps/demo/integration_test/b_test.dart`.
- Assert each recorded `flutter test` call's args contain no entry with `integration_test` and no `-d`.

## Don't

- Don't change `lib/`; a failing case is a found bug — stop and report it.
