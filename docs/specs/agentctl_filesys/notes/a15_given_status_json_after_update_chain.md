---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A15
---
# A15 · Given status.json after update(chain

Given `status.json` after `update(chain, state)` then `update(key, role, model)`,
then the keys are in the fixed order `pid, since, chain, key, role, model, state,
last_event` with `until` only while sleeping, and `agentctl status` renders as today.
