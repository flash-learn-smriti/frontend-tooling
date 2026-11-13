---
id: 02-05
title: "Feature finish and env check on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/feature_finish_test.dart test/publish_plan_test.dart test/lifecycle_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): feature finish and env check on FileStore"
---
# 02-05 · Feature finish and env check on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`featureFinish`, `saveRunRecords` and `envCheck` use the store and `feature.dart` imports `dart:io` no more.

## Do

- `featureFinish`: the state dir removal is `ws.files.delete(dir, recursive: true)` (missing is `Right`); the worktree checks `ws.files.exists`.
- `saveRunRecords`: `ws.files.exists`, copies via `ws.files.read(...).orThrow()` + `ws.write`, the state-dir listing via `ws.files.list(dir)` (non-recursive, same name filter).
- `envCheck`: `ws.files.read` for `.env.dev` and the generated env, folded as today's existence checks.
- Remove the `dart:io` import.

## Don't

- Don't change the set of run records saved or their destination names.
