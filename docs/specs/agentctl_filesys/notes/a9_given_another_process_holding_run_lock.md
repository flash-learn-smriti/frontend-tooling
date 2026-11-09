---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A9
---
# A9 · Given another process holding run.lock

Given another process holding `run.lock`, when `IoLockStore.acquire`, then
`Left(Failure.gate('another chain run holds <path> (pid <n>)'))`; when free, the file holds
`{"pid":<pid>,"started":"<UTC ISO>"}` with no newline and the lock is held until `release`.
