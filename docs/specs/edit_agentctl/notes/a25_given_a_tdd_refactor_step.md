---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A25
---
# A25 · Given a tdd: refactor step

Given a `tdd: refactor` step, when a case moved to another file or group keeps its name, then check passes; when a case was renamed or deleted, then check halts naming it; an added case is fine.
