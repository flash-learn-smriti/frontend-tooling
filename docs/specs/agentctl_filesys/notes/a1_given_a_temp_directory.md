---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A1
---
# A1 · Given a temp directory

Given a temp directory, when `IoFileStore.write(path, text)` then `read(path)`,
then `Right(text)`, parents were created, and `read` of a missing path is
`Left(Failure.fileSystem(path, reason))` with the OS message as `reason` — nothing throws.
