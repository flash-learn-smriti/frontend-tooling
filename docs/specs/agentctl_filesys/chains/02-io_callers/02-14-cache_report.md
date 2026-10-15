---
id: 02-14
title: "Gate cache and gate reports on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/gate_cache.dart
  - tool/agentctl/lib/src/result.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/gate_cache_test.dart test/stack_test.dart test/core/failure_bridge_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): gate cache and gate reports on FileStore"
---
# 02-14 · Gate cache and gate reports on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The gate cache's hashes, load/save, lcov and `writeReport` use the store.

## Do

- `gate_cache.dart`: `inputHash` via `ws.files.exists` + `readBytes`; `load` reads with `ws.files.read` and treats a `Left` or bad JSON as an empty cache as today; `save` via `writeAtomic(files:)`; `readLcov` via `exists`/`read`; `storeLcov` via `ws.files.write` (plain, as today).
- `result.dart` `writeReport`: `ws.files.write(path, json).orThrow()` (plain write, parent created) — take the `FileStore` as a parameter with the usual default if no `Workspace` is in reach.
- Remove the `dart:io` imports.

## Don't

- Don't make `storeLcov` or `writeReport` atomic: they are plain writes today (byte identity is about content, crash semantics stay as they are).
