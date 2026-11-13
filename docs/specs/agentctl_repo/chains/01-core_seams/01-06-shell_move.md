---
id: 01-06
title: "Shell into the workspace area"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D7, D13, D15]
read: []
files:
  - tool/agentctl/lib/src/shell.dart
  - tool/agentctl/lib/src/workspace/domain/shell.dart
  - tool/agentctl/lib/src/workspace/data/io_shell.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_finish_test.dart test/lock_test.dart test/motion_check_test.dart test/sdk_manifest_test.dart test/self_hosting_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): Shell into the workspace area"
---
# 01-06 · Shell into the workspace area

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/test_support|test support]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`Shell` is a domain interface with its `dart:io` implementation in `data/`, and its two test doubles live in [[specs/agentctl_repo/notes/test_support|test support]].

## Do

- Move `ProcResult`, `Shell` and `tail` to `lib/src/workspace/domain/shell.dart` and `IoShell` to `lib/src/workspace/data/io_shell.dart`, unchanged.
- `lib/src/shell.dart` becomes two `export` lines, so no importer changes ([[specs/agentctl_repo/notes/additive_migration|additive migration]]).
- Move `test/_recording_shell.dart` to `test/support/recording_shell.dart` and `test/_flutter_shell.dart` to `test/support/flutter_shell.dart`; each class becomes `extends Fake implements Shell` (`package:mocktail`); fix the imports of every test using them; delete the old files.
- Keep every recording field and reply method name; no `expect` line changes.

## Don't

- Don't change `ProcResult`, `IoShell` or their behaviour.
- Don't make `Shell` return an `Either` (D15).
- Don't move `test/_fixture.dart` or `_gate_workspace.dart`.
