---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D4
---
# D4 · Method set

`read`, `readBytes`, `write`, `writeAtomic`, `append`, `exists`, `type`, `list`, `createDir`, `delete`, `rename`, `copy`, `stat`, `setModified`, `resolveLinks`, `createTemp`, `openAppend` — one interface, the adapter split into `part` files. `chmod` stays a `ws.shell.run` (a process, not a file op). (user: no objection)
