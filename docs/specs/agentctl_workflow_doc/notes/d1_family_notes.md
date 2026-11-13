---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D1
---
# D1 · One note per concept family

Each concept gets one note, flat in `docs/workflow/` and named like the existing notes: `workflow_gates`, `workflow_phases`, `workflow_tdd_modes`, `workflow_ladder` (with the budgets), `workflow_disputes`, `workflow_amendment`, `workflow_review`, `workflow_dependencies`, `workflow_self_hosting` (with the trusted root) and `workflow_architecture`. The existing `workflow_roles_and_models` becomes the roles note and `workflow_enforcement` the protected-paths note. Each member of a family (a phase, a gate, a role, a mode) gets its own heading, so a link names it: `[[workflow_phases#green]]`. `workflow_disputes` is not in the milestone brief: test and gate disputes were restated in five docs, two of them in conflict. (user)
