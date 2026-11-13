---
tags:
  - spec-note
topic: agentctl_constraints
kind: term
---
# plan defect

A deps failure the plan caused, not the network: pub could not solve the workspace with the step's `deps:`. It is never transient, never retried and never overridable; the human fixes the plan and re-runs.

## Facts

- Deps phase halt: `where` `<CC-SS> deps`, reason `plan defect: the step's deps: do not resolve with the workspace`, `details` the [[specs/agentctl_constraints/notes/conflict_report|conflict report]] as the applier returned it, `step` the step id, `infra` and `overridable` false.
- `step-deps` result: `ok: false`, summary `plan defect: deps: of <CC-SS> do not resolve with the workspace`, `data: {tail: <the applier's failure message>}`.
- Every other non-transient pub failure keeps today's texts: `the step's deps: or version: could not be applied` and `deps: and version: of <CC-SS> could not be applied`.
- No `spec-defect` issue is opened.

## Decisions

D4, D9, D12.
