---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A3
---
# A3 · A fact is stated once

Given a concept's signature phrase (the step that writes the note names it), when the current docs are grepped with `grep -l -F` (`docs/guides/planning.md` and `docs/workflow/*.md` other than `workflow_decisions.md` and `workflow_sandbox_findings.md`), then exactly one file matches, and it is the owner note. For example, `Sonnet low → medium → high → Opus medium → Opus high` matches only `docs/workflow/workflow_ladder.md`, and `Decisions > acceptance examples > step text` only `docs/workflow/workflow_disputes.md`. Every other mention of the concept is a wikilink to the owner.

## Decisions

D2, D17.
