---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D30
---
# D30 · Failure text for missing

`read`/`readBytes` of a missing path: `reason` is the OS text (`No such file or directory`); `resolveLinks` likewise; `list` of a missing dir likewise. *(planner)*
