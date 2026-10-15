---
id: 02-12
title: "The transcript through the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D10]
read: []
files:
  - tool/agentctl/lib/src/agents/data/claude_cli.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/agents/data/claude_cli_test.dart test/lock_test.dart test/structure_test.dart"
forbid: ['\bprint\(', '\bFile\(', 'FileMode', 'io_file_store\.dart']
commit: "refactor(agentctl): transcript through FileStore.openAppend"
---
# 02-12 · The transcript through the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]]. · [[specs/agentctl_filesys/notes/claude_cli|ClaudeCli]]

## Goal

`ClaudeCli` streams the transcript through a [[specs/agentctl_filesys/notes/line_sink|LineSink]]; `claude_cli.dart` keeps `dart:io` for `Process` only.

## Do

- `ClaudeCli({..., required this.files})` with `final FileStore files` — required, no default: `agents/data` may not import `workspace/data` (the import-layer rule, `structure_test`'s "no import issues").
- `run`: `final sink = files.openAppend(transcriptPath(spec.sessionId)).orThrow();` replaces the `File(...)..parent.createSync` and `openWrite`; `sink.writeln(line)` per stdout line, `sink.writeln('# stderr: $stderr')` when stderr is not empty, `await sink.close()`. Remove `File`/`FileMode` from the `dart:io` import (`Process` stays).
- `entry.dart` and `lib/agentctl.dart` — its only two construction sites — pass `files: ws.files`.
- `test/agents/data/claude_cli_test.dart` and `test/supervision_test.dart` construct it with `files: const IoFileStore()` (setup only).

## Don't

- Don't buffer lines or change when the sink is closed relative to `exitCode`.
- Don't give `files` a default or import `io_file_store.dart` from `agents/`.
