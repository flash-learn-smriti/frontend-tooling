---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D22
---
# D22 · Re-estimate and actuals

`publish-plan` writes `planned_steps` (agent steps only — human chains have no measured actuals) / `planned_days` and the board Estimate; the In-review wrap-up writes `actual_days` / `steps_per_day_actual` and comments the drift on the feature issue (A44, A45). *(planner: start = earliest `Agent-Phase: start` commit; Target date recompute)*
