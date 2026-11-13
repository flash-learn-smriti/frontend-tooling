---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: behaviour
id: A21
---
# A21 · Given the rewritten docs/guides/planning.md

Given the rewritten `docs/guides/planning.md`, `/plan-feature` skill and
`plan-critic` agent, when `just plan-check TOPIC=agentctl_linked_notes` and `just docs-check`
run, then both are green and no file still describes decisions as a `plan.md` table row.
