---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A7
---
# A7 · Given the real lib/ tree

Given the real `lib/` tree, when the structure test runs, then no hand-written
file outside `lib/src/workspace/data/` (and the rule file) matches `File(`, `Directory(`, `Link(`, `File.`, `Directory.`,
`FileSystemEntity`, `RandomAccessFile`, `IOSink`, `FileMode`, `FileLock` or
`DateTime.now(`.
