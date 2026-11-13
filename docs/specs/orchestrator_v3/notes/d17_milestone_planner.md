---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D17
---
# D17 · Milestone planner

New interactive skill `/plan-milestone <slug>` (Opus) writes `docs/milestones/<slug>.md` in the main checkout on `dev`; `just publish-milestone SLUG=` commits it straight to `dev`, pushes, then creates or updates the GitHub milestone, feature issues, dependencies and board fields (A18–A22, A50). See [[specs/orchestrator_v3/notes/milestone_note|milestone note]].
