---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D8
---
# D8 · what may only grow

In the disputed step, `deps:` may only gain `add:` entries, applied right away, because its deps phase already ran; a later step's `deps:` may change freely, since its deps phase has not. `files:` and `passes_at_red:` may only gain entries in every edited step: a dispute adds what the plan forgot, never takes back what it named. (user: deps and the lists; planner: the lists in every edited step)
