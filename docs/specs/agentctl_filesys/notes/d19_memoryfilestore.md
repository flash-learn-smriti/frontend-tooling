---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D19
---
# D19 · MemoryFileStore

`lib/src/workspace/data/memory_file_store.dart`, an in-memory `FileStore` for tests (and the later test pyramid); agentctl has no `test_support` package, and `plan-check` needs a `lib/` file per step. *(planner)*
