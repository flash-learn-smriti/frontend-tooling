---
id: 10-07
title: "ghCommand and runGh require the file store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D13]
read: []
files:
  - tool/agentctl/lib/src/github/data/repositories/board_repository.dart
  - tool/agentctl/lib/src/github/data/datasources/gh_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/github/data/datasources/gh_command_test.dart test/board_test.dart test/github_cli_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): ghCommand requires its file store"
---
# 10-07 · ghCommand and runGh require the file store

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/file_store|FileStore]].

## Goal

`ghCommand`'s temp files go through the store it is given (D13).

## Do

- `board_repository.dart`: a `final FileStore files;` set from `ws.files` in the initializer list, passed to `ghCommand`.
- `gh_command.dart`: `required FileStore files`, passed to `createTempDir`, `writeAtomic` and `deleteTree`; `runGh` takes and forwards `required FileStore files`.
- Tests: `gh_command_test.dart` (5 calls) and `github_cli_test.dart`'s `runGh` case pass `const IoFileStore()`.

## Don't

- Don't import `workspace/data/` from `github/data/`.
