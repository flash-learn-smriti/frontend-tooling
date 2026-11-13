---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D3
---
# D3 · FileStore shape

Synchronous, absolute paths, `Either<Failure, T>` out of every operation that can fail; `exists`, `type` and `stat` are plain values (they cannot fail: `statSync` answers `notFound`). (user: no objection)
