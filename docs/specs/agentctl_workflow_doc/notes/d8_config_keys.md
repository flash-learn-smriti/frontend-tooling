---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D8
---
# D8 · Name config keys, not their values

A note names a `tool/agentctl/config.yaml` setting by its key (`disputes_per_step`, `review_max_rung`, `step_gate_minutes`), never by its current value, because values change without the docs. The one exception is the ladder's rung shape (Sonnet low → … → Opus high), which is the design. Counts and durations (test files, suite minutes, findings so far) are dropped. (user: no objection)
