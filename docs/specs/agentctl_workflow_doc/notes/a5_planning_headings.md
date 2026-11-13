---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A5
---
# A5 · planning.md keeps its anchors and links the notes

Given chain 01 finished, when `docs/guides/planning.md` is read, then:
- its headings `Milestones`, `The feature lifecycle`, `The spec folder`, `Units of work`, `Step files`, `Dependencies and versions`, `Step size`, `Human chains`, `Self hosting`, `A chain run`, `Rules every agent runs under` and `Halts, resuming, rolling back` all still exist;
- it holds no link to `specs/edit_agentctl/notes/refactor_mode`, `specs/edit_agentctl/notes/trusted_root`, `specs/edit_agentctl/notes/self_hosting` or `specs/agentctl_amend_spec/notes/amendment_limits`;
- it links `workflow_tdd_modes`, `workflow_self_hosting` and `workflow_amendment` instead.

## Decisions

D2, D10.
