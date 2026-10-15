---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# MemoryFileStore

An in-memory [[specs/agentctl_filesys/notes/file_store|FileStore]] for tests: a map of path →
bytes plus a set of directories, answering every method like
[[specs/agentctl_filesys/notes/io_file_store|IoFileStore]] does on a real tree.

Where it lives: `tool/agentctl/lib/src/workspace/data/memory_file_store.dart`,
`class MemoryFileStore implements FileStore` (not registered in the container).

## Facts

- `MemoryFileStore({Map<String, String> files = const {}})` seeds files; parents of a seeded
  path exist implicitly.
- `createTemp` returns `/tmp/<prefix><n>` and records the directory; `resolveLinks` returns the
  normalized path (no links in memory); `openAppend` returns a sink that appends to the
  entry on `writeln`; `stat.modified` is the time of the last write (a fixed epoch is fine).
- `list` sorts like the real adapter; `delete` of a missing path is `Right(unit)`.
- Used by new unit tests only; existing tests keep real temp directories.

## Decisions

D19.
