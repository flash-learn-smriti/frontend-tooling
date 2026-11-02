---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D10
---
# D10 · refusals halt as today

A refusal (the per-step limit, `cannot_amend`, a bad result, a broken rule, a failed plan-check, failed deps) keeps today's halt reason and today's spec-defect issue. The reason goes into the halt details and into one `**Not amended:**` line of the issue ([[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]]). One exception: a plan-amender that returns no structured result halts in `runFixed` with its own reason, and no issue is opened, as for every fixed role. *(planner: the exception)* (user: no objection)
