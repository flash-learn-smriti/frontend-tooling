---
id: 01-01
title: "FileStore: read, bytes, exists, write"
packages: [tool/agentctl]
tdd: strict
decisions: [D3, D4, D7, D8, D20]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store.dart
stubs: |
  // tool/agentctl/lib/src/workspace/domain/file_store.dart
  enum EntryType { file, directory, link, notFound }
  typedef FileEntry = ({String path, EntryType type});
  typedef EntryStat = ({EntryType type, DateTime modified, int size});
  abstract interface class LineSink { void writeln(String line); Future<void> close(); }
  abstract interface class FileStore {
    Either<Failure, String> read(String path);
    Either<Failure, List<int>> readBytes(String path);
    bool exists(String path);
    Either<Failure, Unit> write(String path, String text);
  }
  // tool/agentctl/lib/src/workspace/data/io_file_store.dart
  @LazySingleton(as: FileStore)
  class IoFileStore implements FileStore {
    const IoFileStore();
    @override Either<Failure, String> read(String path) => throw UnimplementedError('tdd-stub');
    @override Either<Failure, List<int>> readBytes(String path) => throw UnimplementedError('tdd-stub');
    @override bool exists(String path) => throw UnimplementedError('tdd-stub');
    @override Either<Failure, Unit> write(String path, String text) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/io_file_store_test.dart
    cases:
      - "write creates the parents and read returns the text (A1)"
      - "read of a missing path is Left(Failure.fileSystem) with the OS message and nothing throws (A1)"
      - "readBytes returns the raw bytes of a file (A1)"
      - "exists is true for a file, a directory and a symlink, false when missing (A4)"
      - "read of a directory is a Left (A1)"
      - "the container resolves FileStore to an IoFileStore (A16)"
passes_at_red: ["the container resolves FileStore to an IoFileStore (A16)"]
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_file_store_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): FileStore with read, bytes, exists and write"
---
# 01-01 · FileStore: read, bytes, exists, write

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]] · [[specs/agentctl_filesys/notes/line_sink|LineSink]].

## Goal

The filesystem has one seam, registered in the container, and the first four operations behave like today's `Workspace.read/write` and `File.readAsBytesSync` without throwing (A1, A4, A16).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.54.2` → `0.55.0` (first step of this chain; no later step of the chain bumps it).
- The two files of `stubs:`; the `@LazySingleton(as: FileStore)` annotation is written at red so the container case can run; `EntryType`, `FileEntry`, `EntryStat` and `LineSink` are declared now (later steps add the methods that use them).
- Every adapter method wraps its `dart:io` call in `try … on FileSystemException catch (e)` and returns `Left(Failure.fileSystem(path, e.osError?.message ?? e.message))`; `read` also maps a `FormatException` (invalid UTF-8) to a `Left`. `exists` is `FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound`. `write` creates the parent directory recursively, then `writeAsStringSync` (plain, not atomic — today's `Workspace.write`).
- Tests use a `Directory.systemTemp.createTempSync` folder and delete it in `tearDown`, as the exemplar does; the symlink case creates one with `Link(...).createSync`.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after writing the annotation, before your self-check; the generated container config is committed.

## Don't

- Don't make any method async or take relative paths: the store is synchronous over absolute paths (D3).
- Don't add `IoFileStore` to `constructedOnlyInData` (D6).
- Don't touch `Workspace` or `state_file.dart` yet (01-07).
