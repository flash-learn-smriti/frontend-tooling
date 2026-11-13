---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D10
---
# D10 · Restack triggers

Every chain preflight, and `just restack TOPIC=`. Hand fixes on a lower chain are merged upward at the next chain boundary; a chain that has already started gets no merge into its own branch until it's done (a mid-step merge would pollute the step's diff), only its PR retarget; a conflict aborts, pushes nothing, halts (A14). Preflight accepts any clean `feat-<t>--NN` branch as its starting point. *(planner: mid-run deferral)*
