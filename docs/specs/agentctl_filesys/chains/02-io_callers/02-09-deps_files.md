---
id: 02-09
title: "Deps on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/commands/deps.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/deps_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): deps on FileStore"
---
# 02-09 · Deps on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`agentctl deps` resolves links, lists packages and reads/sets mtimes through the store.

## Do

- `ws.files.resolveLinks(...).orThrow()` for the root and path-dependency targets; `ws.files.list('packages')`/`list('apps')` non-recursive with the same directory filter.
- `markResolved`: `ws.files.setModified(path, now).orThrow()` for the lock and the package config; `dependenciesStale`: `ws.files.stat(path)` and compare `modified` (a `notFound` type is what a missing file meant today).
- Remove the `dart:io` import (keep `Platform` via `show` if used).

## Don't

- Don't touch `DateTime.now()` in `markResolved` (03-05).
- Don't change the staleness rule or which files are stamped.
