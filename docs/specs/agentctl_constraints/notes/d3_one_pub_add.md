---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D3
---
# D3 · one pub add

Per package: `pub remove` first, then one `pub add` carrying the upgrade descriptors followed by the add descriptors, so pub solves once and an add that needs a raised constraint works in the same step. (user)
