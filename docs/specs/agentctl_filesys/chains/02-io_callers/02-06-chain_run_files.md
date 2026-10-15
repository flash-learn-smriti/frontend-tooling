---
id: 02-06
title: "ChainRun's files on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart test/core/layout/import_rules_test.dart test/core/layout/placement_rules_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): chain run files on FileStore"
---
# 02-06 · ChainRun's files on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

Every direct file site of [[specs/agentctl_filesys/notes/chain_run|ChainRun]] uses `ws.files` or a helper with `files:`; the file keeps `dart:io` for `stdout`/`exit` only.

## Do

- needs-sync flag: `ws.files.exists`, `writeAtomic(paths.needsSync, '', files: ws.files)`, `ws.files.delete`; halt file: `ws.files.delete(paths.halt(tag))` without the exists guard.
- Crash log: `ws.files.writeAtomic(path, text)` folded — a `Left` is ignored exactly as the caught `FileSystemException` is today (silent, `where` kept), never thrown (A13).
- Transcript read-back in `reconcileLedger`: `ws.files.exists(paths.log(session))` then `ws.files.read(...).orThrow()` split with `const LineSplitter()`.
- Chain notes dir: `ws.files.delete(ws.abs(dir), recursive: true)`; ledger copy: `ws.write(target, ws.files.read(ledger.path).orThrow())`; history: `appendLine(..., files: ws.files)` and `tokenBudget` via `ws.files.exists`/`read` + `LineSplitter`.
- Every `writeAtomic`/`readJson` call in the file passes `files: ws.files` (bench, review state, disputes, allow-removed, run note).

## Don't

- Don't change any ledger row or state-file content: this step moves I/O only.
- Don't touch `InProgress`/`HaltRecord` call shapes beyond adding `files: ws.files`.
