---
id: 02-07
title: "Repo and the secret scan on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/repo.dart
  - tool/agentctl/lib/src/orchestrator/secrets.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/repo_retry_test.dart test/secrets_test.dart test/structure_test.dart test/core/layout/construction_rules_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): repo and secret scan on FileStore"
---
# 02-07 · Repo and the secret scan on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`gitDirOf`, `_addedText`, `_envStamp`, `_readText` and the TLS listing use the store; both files drop `dart:io`.

## Do

- `repo.dart` `gitDirOf(root, {FileStore files = const IoFileStore()})` (top-level, no workspace in reach): `files.type(dotGit, followLinks: false)` tells dir from file, `ws.files.read` for the `.git` file, `ws.files.exists`, `ws.files.resolveLinks(...).orThrow()`; `_addedText`: `ws.files.type(path) == EntryType.file` then `utf8.decode(ws.files.readBytes(path).orThrow(), allowMalformed: true)`.
- `secrets.dart` `_envStamp`: `ws.files.stat(path)` → null when `notFound`, else `'${modified.microsecondsSinceEpoch}:${size}'`; `_readText(files, path)`: `readBytes` folded — a `Left` throws `GateError('cannot read $path for the secret scan: $reason')`, `reason` now the OS message (`Permission denied`) where today's `e.message` was Dart's generic `Cannot open file` (D7; the one wording change on this path, A13); `.env.dev`/`.env.example` via `ws.files.exists`; the TLS dir via `ws.files.list(dir, recursive: true, followLinks: false)`.
- Keep the `_readText` signature change minimal: it takes the `Workspace` (or its `files`) and the absolute path.

## Don't

- Don't change the secret-scan's set of files or the stamp format.
- Don't let `_readText` return partial text on a failure: fail closed as today.
