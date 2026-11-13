---
tags:
  - spec-note
topic: agentctl_finish
kind: behaviour
id: A6
---
# A6 · A second run changes nothing

Given a spec `migrate-notes` already converted, when it runs again, then it writes nothing,
reports `changed: []` and exits 0 while the note rules pass. Given a spec whose `plan.md` is
already `format: 4` (`pref_sync`), then no file of it changes.

## Decisions

D9, D10.
