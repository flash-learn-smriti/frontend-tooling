---
id: 02-10
title: "Orchestrator gates and green on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/src/commands/green.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/quick_gate_test.dart test/workspace_gate_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): orchestrator gates and green on FileStore"
---
# 02-10 · Orchestrator gates and green on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The check, quick and chain gates' file reads, the lcov handling and green's stub scan use the store.

## Do

- `orchestrator_gates.dart`: the trusted `--config` read via `ctx.ws.files.exists`/`read` (keep `ForbidRule.load(ctx.ws, read: (_) => …)` shape, feeding it the read text); `_sourcesNow` via `ws.files.list(lib, recursive: true)` + `read`; pubspec read; lcov via `ws.files.exists`/`delete`/`read`; `readAllowRemoved` via `exists`/`read`.
- `green.dart`: the stub scan lists `lib/` with `ws.files.list(dir, recursive: true)` (`.dart` files) and reads with `ws.files.read`.
- Remove the `dart:io` imports from both.

## Don't

- Don't change the gate JSON or summaries.
- Don't change what the stub scan matches.
