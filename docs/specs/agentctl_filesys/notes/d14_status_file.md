---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D14
---
# D14 · Status file

[[specs/agentctl_filesys/notes/status_record|StatusRecord]] with the fixed order `pid, since, chain, key, role, model, state, until, last_event`, nulls omitted: the one byte change ([[specs/agentctl_filesys/notes/byte_identity|byte identity]]). (user)
