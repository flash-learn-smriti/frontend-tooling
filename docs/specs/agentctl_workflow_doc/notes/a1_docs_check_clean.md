---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A1
---
# A1 · The vault stays clean after every step

Given any step of this feature committed, when `just docs-check` runs, then it prints `docs vault clean`. Every wikilink and `#Heading` resolves, including the links `requirements.md` and `plan.md` hold.

## Decisions

D18.
