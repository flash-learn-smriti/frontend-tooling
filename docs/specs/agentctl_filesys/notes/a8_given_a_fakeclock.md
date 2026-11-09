---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A8
---
# A8 · Given a FakeClock

Given a `FakeClock`, when the ledger appends, a lock is taken, a damaged state
file is quarantined, the status heartbeat refreshes `current.json`, `newSpec`/`progress`
stamp a date, `tracking`/`publish-plan` pick today, and `deps` marks a resolve, then every
timestamp is the fake's and none is `DateTime.now()`.
