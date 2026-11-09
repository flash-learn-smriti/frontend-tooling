---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D8
---
# D8 · Op semantics

`delete` of a missing path is `Right(unit)`; `list` returns full paths sorted; `createDir` is recursive; `write`, `writeAtomic`, `append`, `copy` and `openAppend` create parents; `append(path, line)` writes `'$line\n'` flushed; `writeAtomic` is tmp + rename with flush; `read` of invalid UTF-8 is a `Left`. *(planner)*
