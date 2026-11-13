---
id: 02-04
title: "Feature start on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_finish_test.dart test/publish_plan_test.dart test/lifecycle_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): feature start on FileStore"
---
# 02-04 · Feature start on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`featureStart`'s worktree checks, env copies and spec move use the store.

## Do

- Every `Directory(wt).existsSync()` in the start path → `ws.files.exists(wt)`; a second `Workspace` built for the worktree passes `files: ws.files`.
- `copyLocalEnv`: `to.write(env, from.read(env))` stays (facade); the tls copy goes through `_copyDir`.
- `_copyDir(files, from, to)`: `files.list(from, recursive: true)` files only, `files.copy` each (creates parents); `moveSpec`: `_copyDir` then `files.delete(from, recursive: true)`.
- `writeDummyEnv` through the facade or `ws.files.write`.
- Leave `featureFinish`, `saveRunRecords` and `envCheck` for 02-05.

## Don't

- Don't change which files the env copy and tls copy include.
- Don't touch `DateTime.now()` in publish-plan dates (03-04).
