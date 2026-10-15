---
id: 01-03
title: "FileStore: type, list, stat, setModified"
packages: [tool/agentctl]
tdd: strict
decisions: [D3, D4, D8, D30]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store_entries.dart
stubs: |
  // added to FileStore; implemented in part 'io_file_store_entries.dart' as `extension on IoFileStore` helpers the class forwards to (bodies throw UnimplementedError('tdd-stub'))
  EntryType type(String path, {bool followLinks = true});
  Either<Failure, List<FileEntry>> list(String dir, {bool recursive = false, bool followLinks = true});
  EntryStat stat(String path);
  Either<Failure, Unit> setModified(String path, DateTime time);
tests:
  - file: tool/agentctl/test/workspace/data/io_file_store_entries_test.dart
    cases:
      - "type answers file, directory and notFound (A4)"
      - "type of a symlink is link only with followLinks false, else the target's type (A4)"
      - "list returns the directory's entries with their types sorted by path (A4)"
      - "list with recursive descends and list of a missing directory is a Left (A4)"
      - "stat gives type, modified and size, and notFound for a missing path (A4)"
      - "setModified changes the mtime stat reports (A4)"
passes_at_red: []
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_file_store_entries_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): FileStore type, list, stat and setModified"
---
# 01-03 · FileStore: type, list, stat, setModified

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]].

## Goal

Directory walks, entity type checks and mtimes (`deps.dart`, `secrets.dart`, `sdk_manifest.dart`, every `listSync`) have a store method (A4).

## Do

- `io_file_store.dart` gets `part 'io_file_store_entries.dart';` and the four methods forward to private helpers in the part, so the main file stays small.
- `type`: `FileSystemEntity.typeSync(path, followLinks: followLinks)` mapped to `EntryType` (`link` only when `followLinks` is false and the entry is a symlink).
- `list`: `Directory(dir).listSync(recursive: recursive, followLinks: followLinks)`, each entity's runtime type (`File`/`Directory`/`Link`) as its `EntryType`, full paths as `listSync` gives them, sorted by path; a missing directory is the usual `Left`.
- `stat`: `FileStat.statSync(path)` → `(type, modified, size)`; `notFound` carries what `statSync` reports (`size` −1).
- `setModified`: `File(path).setLastModifiedSync(time)` (a directory or missing path is a `Left`).

## Don't

- Don't return relative paths from `list`; callers join and compare absolute paths today.
- Don't filter `list` by type: callers do (`whereType`-style) and that stays theirs.
