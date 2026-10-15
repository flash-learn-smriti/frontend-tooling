---
id: 02-16
title: "gh input through the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/github/data/datasources/gh_command.dart
  - tool/agentctl/lib/src/orchestrator/state_file.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/github/data/datasources/gh_command_test.dart test/state_file_test.dart test/structure_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.', 'io_file_store\.dart']
commit: "refactor(agentctl): gh input file through FileStore"
---
# 02-16 · gh input through the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`ghCommand`'s `@INPUT` temp file goes through the store without changing its callers; `gh_command.dart` has no `dart:io`.

## Do

- `state_file.dart` (legacy, so defaults are allowed) gains two helpers beside `writeAtomic`: `String createTempDir(String prefix, {FileStore files = const IoFileStore()}) => files.createTemp(prefix).orThrow();` and `void deleteTree(String path, {FileStore files = const IoFileStore()}) => files.delete(path, recursive: true).orThrow();`.
- `gh_command.dart` (`github/data`, which may not import `workspace/data`) uses them: `final dir = createTempDir('agentctl_gh_'); final inputPath = '$dir/in'; writeAtomic(inputPath, input);` and `deleteTree(dir)` in the `finally`; the `dart:io` import goes. Its signature and the six adapter call sites don't change.
- `gh_command_test.dart` keeps its temp-file case.

## Don't

- Don't give `ghCommand` a `FileStore` parameter: its callers are area files too and would need one each (`agentctl_commands` injects).
- Don't change the temp prefix or the `@INPUT` replacement.
