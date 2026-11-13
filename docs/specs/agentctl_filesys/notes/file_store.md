---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# FileStore

The one filesystem seam of agentctl: a synchronous interface over absolute paths whose
fallible operations return `Either<Failure, T>`.

Where it lives: `tool/agentctl/lib/src/workspace/domain/file_store.dart`,
`abstract interface class FileStore`, with `EntryType`, `FileEntry`, `EntryStat` and
[[specs/agentctl_filesys/notes/line_sink|LineSink]] beside it.

## Facts

```dart
enum EntryType { file, directory, link, notFound }
typedef FileEntry = ({String path, EntryType type});
typedef EntryStat = ({EntryType type, DateTime modified, int size});

abstract interface class FileStore {
  Either<Failure, String> read(String path);
  Either<Failure, List<int>> readBytes(String path);
  bool exists(String path);                       // any entry type, links included
  Either<Failure, Unit> write(String path, String text);        // plain, parents created
  Either<Failure, Unit> writeAtomic(String path, String text);  // tmp + flush + rename
  Either<Failure, Unit> append(String path, String line);       // '$line\n', flushed
  Either<Failure, Unit> delete(String path, {bool recursive = false}); // missing → Right
  Either<Failure, Unit> createDir(String path);                 // recursive
  EntryType type(String path, {bool followLinks = true});
  Either<Failure, List<FileEntry>> list(String dir, {bool recursive = false, bool followLinks = true}); // full paths, sorted
  EntryStat stat(String path);                                  // notFound when missing
  Either<Failure, Unit> setModified(String path, DateTime time);
  Either<Failure, Unit> rename(String from, String to);
  Either<Failure, Unit> copy(String from, String to);           // one file, parents created
  Either<Failure, String> resolveLinks(String path);
  Either<Failure, String> createTemp(String prefix);            // under the system temp dir
  Either<Failure, LineSink> openAppend(String path);
}
```

- A failure is `Failure.fileSystem(path, reason)`, `reason` the OS message
  (`e.osError?.message ?? e.message`); `orThrow()` turns it into
  `GateError('<path>: <reason>')` (D7).
- Registered `@LazySingleton(as: FileStore)` by
  [[specs/agentctl_filesys/notes/io_file_store|IoFileStore]]; tests use
  [[specs/agentctl_filesys/notes/memory_file_store|MemoryFileStore]] or a real temp dir.
- Legacy code reaches it as [[specs/agentctl_filesys/notes/store_defaults|store defaults]] says.

## Decisions

D3, D4, D7, D8.
