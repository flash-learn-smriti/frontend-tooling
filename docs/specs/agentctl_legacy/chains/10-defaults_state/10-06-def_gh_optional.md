---
id: 10-06
title: "ghCommand accepts a file store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D13, D14]
read: []
files:
  - tool/agentctl/lib/src/github/data/datasources/gh_command.dart
  - tool/agentctl/lib/src/github/data/repositories/github_repository.dart
  - tool/agentctl/lib/src/github/data/repositories/github_issues.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/github/data/datasources/gh_command_test.dart test/github_cli_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): ghCommand accepts a file store"
---
# 10-06 · ghCommand accepts a file store

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/file_store|FileStore]].

## Goal

`ghCommand` can be given the store its temp files use, since `github/data` may not import `workspace/data` (D13).

## Do

- `gh_command.dart`: `ghCommand` takes `FileStore? files` (unused until 10-07), importing the domain `file_store.dart`.
- `github_repository.dart` (2 calls) and `github_issues.dart` (3 calls): `files: ws.files`.

## Don't

- Don't make it required yet (10-07).
