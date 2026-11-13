---
id: 01-07
title: "Workspace and the state-file helpers on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/workspace.dart
  - tool/agentctl/lib/src/orchestrator/state_file.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/state_file_test.dart test/gates/data/run_sh_launcher_test.dart test/motion_check_test.dart test/workspace/data/repositories/git_repository_remote_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity']
commit: "refactor(agentctl): Workspace and state-file helpers on FileStore"
---
# 01-07 · Workspace and the state-file helpers on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The ~150 `ws.exists/read/write` sites and the 28 helper sites go through the store with no call-site change.

## Do

- `Workspace(this.root, this.shell, {this.gitDir, this.files = const IoFileStore()})` with `final FileStore files`; `exists(rel)` → `files.exists(abs(rel))`; `read(rel)` → `files.read(abs(rel)).orThrow()`; `write(rel, content)` → `files.write(abs(rel), content).orThrow()`. `discover` passes nothing (default). Remove the `dart:io` import.
- `state_file.dart`: `writeAtomic(path, text, {FileStore files = const IoFileStore()})` → `files.writeAtomic(path, text).orThrow()`; `appendLine(path, line, {files})` → `files.append(path, line).orThrow()`; `readJson(path, parse, {log, files})`: `files.exists`, `files.read(path).orThrow()`, the quarantine loop with `files.exists` and `files.rename(...).orThrow()`. `uuid`, `sha256Of`, `sha256OfText` unchanged. `dart:io` import gone.
- `test/state_file_test.dart` keeps every case; only imports may change.

## Don't

- Don't make `Workspace.read` return an `Either`: it stays the throwing facade (D5).
- Don't touch `DateTime.now()` in `readJson` (03-03).
- Don't change `exists` semantics: links and directories still count.
