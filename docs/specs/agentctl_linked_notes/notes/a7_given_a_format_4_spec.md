---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A7
---
# A7 · Given a format-4 spec

Given a format-4 spec, when a step's `decisions:` names `D22` and no decision note
declares it, then `plan-check` reports `decision D22 has no note`; with the note it reports
nothing, and the format-3 message `decision D22 is not in plan.md` is never reported at
format 4.
