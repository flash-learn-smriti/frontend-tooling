---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D13
---
# D13 · the amended step reaches every phase

`StepPipeline` re-reads the step by id from the run state's `chain` before each phase, so snap, polish and check, and every later step, see an amendment made during green. `PlanAmender.apply` reloads `plan` and `chain`; `ChainRun` stays as it is. *(planner)*
