---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A8
---
# A8 · Given a format-4 spec whose step

Given a format-4 spec whose step cites `A31` in a test case name and `A3` in another,
when `plan-check` runs, then `A31` is reported as citing no behaviour note of the spec and
`A3` is not.
