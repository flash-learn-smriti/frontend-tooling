---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D4
---
# D4 · any solve failure is a plan defect

Any pub output containing `version solving failed` in the deps phase or `step-deps`, from `add:`, `upgrade:` or `remove:` alike, is a non-transient plan defect carrying the conflict report. Every other pub failure keeps today's path. (user)
