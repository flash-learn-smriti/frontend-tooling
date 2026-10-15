---
id: 01-02
title: "FileStore: writeAtomic, append, delete, createDir"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D7, D8]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/file_store.dart
  - tool/agentctl/lib/src/workspace/data/io_file_store.dart
stubs: |
  // added to FileStore (domain) and IoFileStore (data), each adapter body throwing UnimplementedError('tdd-stub')
  Either<Failure, Unit> writeAtomic(String path, String text);
  Either<Failure, Unit> append(String path, String line);
  Either<Failure, Unit> delete(String path, {bool recursive = false});
  Either<Failure, Unit> createDir(String path);
tests:
  - file: tool/agentctl/test/workspace/data/io_file_store_write_test.dart
    cases:
      - "writeAtomic replaces the content and leaves no .tmp file (A2)"
      - "after writeAtomic a stray .tmp planted beside the path never changes what read returns (A2)"
      - "append twice on a missing file yields line, newline, line, newline, parents created (A3)"
      - "delete removes a file and is Right(unit) for a missing path (A3)"
      - "delete with recursive removes a tree and without it is a Left for a non-empty directory (A3)"
      - "createDir creates every missing parent and is Right(unit) when it exists (A3)"
passes_at_red: []
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/io_file_store_write_test.dart test/workspace/data/io_file_store_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): FileStore writeAtomic, append, delete and createDir"
---
# 01-02 · FileStore: writeAtomic, append, delete, createDir

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/file_store|FileStore]] · [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]].

## Goal

The four write-side operations of `state_file.dart` and the recursive deletes become store methods with today's semantics (A2, A3).

## Do

- `writeAtomic` is today's `state_file.dart` body: `File('$path.tmp')`, parent created, `writeAsStringSync(text, flush: true)`, `renameSync(path)`.
- `append` is today's `appendLine` body: parent created, `writeAsStringSync('$line\n', mode: FileMode.append, flush: true)`.
- `delete`: `FileSystemEntity.typeSync` decides `File` or `Directory`; `notFound` is `Right(unit)`; `Directory.deleteSync(recursive: recursive)`; a `FileSystemException` is the usual `Left`.
- `createDir`: `Directory(path).createSync(recursive: true)`.
- Keep the `Left` mapping of 01-01 for every method; no method throws.

## Don't

- Don't delete `writeAtomic`/`appendLine` from `state_file.dart` yet (01-07 makes them delegate).
- Don't make `delete` of a missing path a `Left`: callers today check `existsSync` first and that check goes away (D8).
