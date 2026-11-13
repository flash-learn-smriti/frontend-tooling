---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D7
---
# D7 · state in plan order

The current constraint is the baseline's, updated in plan order: an earlier step's `upgrade:` or `add:` sets it, a `remove:` drops the package. Within a step: removes, then upgrades, then adds, as the applier runs them. (user: no objection)
