---
id: 02-02
title: "Entry: tooling snapshot and the gate binary on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/lock_test.dart test/self_hosting_paths_test.dart test/core/layout/construction_rules_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): entry tooling snapshot and compile on FileStore"
---
# 02-02 · Entry: tooling snapshot and the gate binary on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

`toolsOffSandboxPath`, `pinGitDir`, `snapshotTooling` and `compileAgentctl` use the store.

## Do

- `toolsOffSandboxPath(ws.files.exists)` instead of `File.existsSync` (keep the function's parameter shape: a `bool Function(String)`).
- `pinGitDir`: `ws.files.resolveLinks(...).orThrow()` and `ws.files.type(dotGit) == EntryType.file`; it passes `files: ws.files` to `gitDirOf` once 02-07 adds that parameter (today's call shape until then).
- `snapshotTooling`: `ws.files.delete(paths.toolingDir, recursive: true)` (a missing dir is `Right`, so the `existsSync` guard goes), `ws.files.createDir`, `writeAtomic(..., files: ws.files)`; the `chmod` stays `ws.shell.run('chmod', …)`.
- `compileAgentctl`: `ws.files.list(libDir, recursive: true)` filtered to `.dart` files, sorted as today, `readBytes` for the hash; stamp read via `ws.files.exists`/`read`; `writeAtomic` with `files:`.
- Leave `_compileTrusted`, `sandboxLayout` and `writeSettings` as they are (02-03); the `dart:io` import stays until then.

## Don't

- Don't change what is hashed or the stamp format: a changed hash recompiles every run.
- Don't move `chmod` into the store (D4).
