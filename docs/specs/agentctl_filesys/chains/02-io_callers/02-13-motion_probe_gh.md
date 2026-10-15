---
id: 02-13
title: "Motion check and probe context on the store"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/commands/motion_check.dart
  - tool/agentctl/lib/src/commands/probe_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/motion_check_test.dart test/probe_context_test.dart"
forbid: ['\bprint\(', '\bFile\(', '\bDirectory\(', 'FileSystemEntity', '\bFile\.', '\bDirectory\.']
commit: "refactor(agentctl): motion check, probe context and gh input on FileStore"
---
# 02-13 · Motion check and probe context on the store

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The motion scan and the probe's temp state dir use the store.

## Do

- `motion_check.dart`: package and `lib/` listings via `ws.files.list`; `dart:io` import gone.
- `probe_context.dart` (legacy, so a default is allowed): `probeContext(..., {FileStore files = const IoFileStore()})`; the state dir via `files.createTemp('agentctl_probe_')`, `StatePaths(dir, files: files)`, transcript lines via `files.read(...).orThrow()` + `const LineSplitter()`, `files.delete(dir, recursive: true)` in the `finally`; `dart:io` import gone.
- `probeContext` receives its runner through the `runnerFor` callback and constructs no `ClaudeCli`; nothing to pass there.

## Don't

- Don't change the temp prefix `agentctl_probe_`.
- Don't touch `gh_command.dart` (02-16).
