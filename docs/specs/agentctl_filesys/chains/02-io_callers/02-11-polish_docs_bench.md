---
id: 02-11
title: "Polish, docs check and bench on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/commands/polish.dart
  - tool/agentctl/lib/src/commands/docs_check.dart
  - tool/agentctl/lib/src/commands/bench.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/polish_test.dart test/docs_check_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): polish, docs check and bench on FileStore"
---
# 02-11 · Polish, docs check and bench on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The polish snapshot, the vault walk and the benchmark discovery use the store.

## Do

- `polish.dart`: test dirs via `ws.files.list(dir, recursive: true)` + `read`; snapshot via `ws.write`/`ws.exists`/`ws.read`; package roots via non-recursive `list` + pubspec reads.
- `docs_check.dart`: the vault listing (non-recursive, then recursive per folder) via `ws.files.list` with the same filters; docs via the facade.
- `bench.dart`: package dirs and `benchmark/` via `ws.files.list`; baseline via the facade.
- Remove the `dart:io` imports.

## Don't

- Don't change the ordering of listed files where today's code sorts; where it doesn't, `list`'s sorted output is fine.
