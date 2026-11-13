---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D8
---
# D8 · amender keeps upgrade:

In the disputed step the plan-amender may not change `upgrade:` (like `remove:`), and a package new to the disputed step's `deps:` may not bring upgrades. Later steps' `upgrade:` may change freely. *ponytail:* a dispute that needs a raised constraint mid-step halts as a refused amendment. (user)
