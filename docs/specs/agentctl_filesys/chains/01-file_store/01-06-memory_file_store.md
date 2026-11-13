---
id: 01-06
title: "MemoryFileStore"
packages: [tool/agentctl]
tdd: strict
decisions: [D19, D8]
read: []
files:
  - tool/agentctl/lib/src/workspace/data/memory_file_store.dart
stubs: |
  // tool/agentctl/lib/src/workspace/data/memory_file_store.dart
  /// An in-memory FileStore for tests: every method answers like IoFileStore on a real tree.
  class MemoryFileStore implements FileStore {
    MemoryFileStore({Map<String, String> files = const {}});
    // every FileStore method, each throwing UnimplementedError('tdd-stub')
  }
tests:
  - file: tool/agentctl/test/workspace/data/memory_file_store_test.dart
    cases:
      - "write then read round-trips and read of a missing path is Left(Failure.fileSystem) (A14)"
      - "writeAtomic, append and delete behave as on disk, delete of a missing path being Right (A14)"
      - "type and exists answer file, directory and notFound, parents of a seeded path existing (A14)"
      - "list is sorted, carries types and descends with recursive; a missing directory is a Left (A14)"
      - "rename, copy, resolveLinks and createTemp behave as on disk (A14)"
      - "openAppend appends lines readable after close and stat reports the size (A14)"
passes_at_red: []
exemplar: tool/agentctl/test/core/failure_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/memory_file_store_test.dart"
forbid: ['\bprint\(', 'dart:io']
commit: "feat(agentctl): MemoryFileStore"
---
# 01-06 · MemoryFileStore

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/memory_file_store|MemoryFileStore]] · [[specs/agentctl_filesys/notes/file_store|FileStore]].

## Goal

A unit test can run store-backed code against memory instead of a temp directory (A14).

## Do

- State: `Map<String, List<int>> _files` and `Set<String> _dirs`, paths normalized with `package:path`; a seeded file's parents exist implicitly; `createTemp` returns `/tmp/<prefix><counter>` and records it as a directory.
- Each method mirrors the note's semantics: `Left(Failure.fileSystem(path, 'No such file or directory'))` for a missing source, `'Is a directory'` for reading a directory, `'Directory not empty'` for a non-recursive delete of one with children; `stat.modified` is the time of the last write to that path (start at `DateTime.utc(2026)` and increment per write) and `setModified` overrides it.
- `openAppend` returns a sink whose `writeln` appends `'$line\n'` to the entry at once; `close` completes.
- No `dart:io` import in this file.

## Don't

- Don't register it in the container; tests construct it.
- Don't model permissions or links beyond `resolveLinks` returning the normalized path.
