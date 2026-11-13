---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# IoFileStore

The `dart:io` adapter of [[specs/agentctl_filesys/notes/file_store|FileStore]]: the only
hand-written lib code allowed to name `File`, `Directory`, `FileSystemEntity`, `RandomAccessFile`
or `IOSink` (with `IoLockStore`).

Where it lives: `tool/agentctl/lib/src/workspace/data/io_file_store.dart`, `const`,
`@LazySingleton(as: FileStore)`; `part` files `io_file_store_entries.dart`
(`type`, `list`, `stat`, `setModified`), `io_file_store_moves.dart` (`rename`, `copy`,
`resolveLinks`, `createTemp`) and `io_file_store_sink.dart` (`openAppend`).

## Facts

- Every method wraps its `dart:io` call in `try { … } on FileSystemException catch (e)` and
  returns `Left(Failure.fileSystem(path, e.osError?.message ?? e.message))`; a
  `FormatException` from `readAsStringSync` (invalid UTF-8) becomes a `Left` too.
- `exists` is `FileSystemEntity.typeSync(path) != notFound`; `type` maps
  `FileSystemEntityType` to `EntryType`; `stat` uses `statSync` (never throws).
- `list` uses `listSync(recursive:, followLinks:)`, maps each entity's runtime type
  (`File`/`Directory`/`Link`) and sorts by path.
- `writeAtomic` and `append` are today's `state_file.dart` bodies; `write` is today's
  `Workspace.write`.
- Not in `constructedOnlyInData`: a `const IoFileStore()` default is allowed in legacy
  classes (D6).

## Decisions

D6, D7, D8.
