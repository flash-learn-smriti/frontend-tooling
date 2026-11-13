---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D16
---
# D16 · chains and versions

Chain 01: plan-check (parsing, shape, baseline, equality, state, amender). Chain 02: the run side (conflict report, applier, deps phase, `step-deps`); it needs chain 01's `upgrade` field. Chain 03: docs, by hand. `tool/agentctl` takes a minor version per agent chain (new behaviour) and a patch for the docs chain. *(planner)*
