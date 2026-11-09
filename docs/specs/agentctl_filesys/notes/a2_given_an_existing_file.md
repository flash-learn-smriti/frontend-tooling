---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A2
---
# A2 · Given an existing file

Given an existing file, when `writeAtomic(path, text)`, then the content is
replaced, no `<path>.tmp` remains, and a stray `<path>.tmp` left by a kill never changes
what `read(path)` returns.
