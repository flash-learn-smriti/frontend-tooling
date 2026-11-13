---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A3
---
# A3 · Given a missing file

Given a missing file, when `append(path, line)` twice, then the file holds
`line\nline\n`; `delete` of a missing path is `Right(unit)`; `delete(dir, recursive: true)`
removes a tree; `createDir` creates every missing parent.
