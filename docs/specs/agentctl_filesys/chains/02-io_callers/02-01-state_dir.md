---
id: 02-01
title: "Ledger, StatePaths and halt memory on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7, D20]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/ledger.dart
  - tool/agentctl/lib/src/orchestrator/paths.dart
  - tool/agentctl/lib/src/orchestrator/halt_memory.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/state_file_test.dart test/lock_test.dart test/secrets_test.dart test/core/di/run_scope_test.dart test/gates/data/run_sh_launcher_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): ledger, state paths and halt memory on FileStore"
---
# 02-01 · Ledger, StatePaths and halt memory on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/state_paths|StatePaths]] · [[specs/agentctl_filesys/notes/in_progress|InProgress]] · [[specs/agentctl_filesys/notes/halt_record|HaltRecord]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The state directory's own file work (ledger lines, `current.json`, briefs, `ensure`, the SDK probe, halt hashes) goes through the store; `dart:io` leaves these three files.

## Do

- `tool/agentctl/pubspec.yaml`: version `0.55.0` → `0.56.0` (first step of this chain; no later step of the chain bumps it).
- `Ledger(this.path, {this.files = const IoFileStore()})`: `append` → `appendLine(path, line, files: files)`; `read()` → `files.exists` then `files.read(path).orThrow()` split with `const LineSplitter()` (same skip-and-count loop). `InProgress.load/save/refresh/clear` take `{FileStore files = const IoFileStore()}` and pass it to `readJson`/`writeAtomic`/`files.delete`.
- `StatePaths(this.dir, {this.files = const IoFileStore()})` with `final FileStore files`: `writeBrief` passes `files:`; `ensure()` folds `files.createDir` per dir; `resolveFlutterSdk(shell, {FileStore files = const IoFileStore()})` and `flutterSdkProblem(root, {files})` (top-level, no paths object in reach) use `files.resolveLinks(root).orThrow()` and `files.exists` for the two checks and `files.write(probe, '')` then `files.delete(probe)` for the writability probe, mapping a `Left` to today's problem text instead of catching `FileSystemException` (A13).
- `halt_memory.dart`: `_treeHash` reads untracked files with `ws.files.exists` and `ws.files.readBytes(...).orThrow()`; `_planHash` lists the chain dir with `ws.files.list(dir, recursive: true)` (files only), sorted, and `readBytes`. `HaltRecord.save/load` take `{FileStore files = const IoFileStore()}`.
- Remove the `dart:io` import from the three files (keep `dart:io` in `paths.dart` only if `Platform`/`pid` need it, via `show`).

## Don't

- Don't change `ensure()`'s directory list or the probe file name `.agentctl-probe-$pid`.
- Don't reorder the hashed inputs in `_treeHash`/`_planHash`: the halt-memory hashes must stay equal for the same tree.
- Don't touch `DateTime.now()` in `ledger.dart` (03-03).
