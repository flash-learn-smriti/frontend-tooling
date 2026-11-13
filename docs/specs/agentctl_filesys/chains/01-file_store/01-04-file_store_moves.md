---
id: 01-04
title: "FileStore: rename, copy, resolveLinks, createTemp"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D7, D8, D30]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store_moves.dart
stubs: |
  // added to FileStore; implemented in part 'io_file_store_moves.dart' (bodies throw UnimplementedError('tdd-stub'))
  Either<Failure, Unit> rename(String from, String to);
  Either<Failure, Unit> copy(String from, String to);
  Either<Failure, String> resolveLinks(String path);
  Either<Failure, String> createTemp(String prefix);
tests:
  - file: tool/agentctl/test/workspace/data/io_file_store_moves_test.dart
    cases:
      - "rename moves a file and replaces an existing target (A4)"
      - "rename of a missing source is a Left (A4)"
      - "copy copies the bytes and creates the target's parents (A4)"
      - "copy of a missing source is a Left (A4)"
      - "resolveLinks follows a symlink to its target and is a Left for a missing path (A4)"
      - "createTemp makes an empty directory under the system temp dir whose name starts with the prefix (A4)"
passes_at_red: []
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_file_store_moves_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): FileStore rename, copy, resolveLinks and createTemp"
---
# 01-04 · FileStore: rename, copy, resolveLinks, createTemp

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]].

## Goal

The binary swap, tree copies, symlink resolution and temp dirs (`entry.dart`, `feature.dart`, `native_assets.dart`, `gh_command.dart`, `probe_context.dart`) have a store method (A4).

## Do

- `io_file_store.dart` gets `part 'io_file_store_moves.dart';` and forwards the four methods.
- `rename`: `File(from).renameSync(to)` (a directory source uses `Directory`; pick by `typeSync`).
- `copy`: one file, `File(from).copySync(to)` after creating `to`'s parent; recursive tree copies stay in the callers as a `list` + `copy` loop.
- `resolveLinks`: `FileSystemEntity(path).resolveSymbolicLinksSync()` — use `File(path)` for a file and `Directory(path)` for a directory, by `typeSync(followLinks: false)` falling back to `Directory` when unsure.
- `createTemp`: `Directory.systemTemp.createTempSync(prefix).path`.

## Don't

- Don't implement a recursive copy in the store: three callers each copy a tree their own way (skip `.lock`, env files) and keep doing so with `list` + `copy`.
