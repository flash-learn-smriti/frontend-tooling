---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D20
---
# D20 · the gate arbiter

One arbiter role and schema for both kinds of dispute. `Arbiter.arbitrateGate` runs the disputed phase's gate itself and gives its result to the arbiter, as `arbitrate` runs the disputed test, under key `<id>/<phase>/arbiter`. Its prompt gains a gate-dispute section: `spec_wrong` only when `passes_at_red:` or `files:` must grow, anything else `implementer_wrong` with instructions for the agent. *(planner)*
