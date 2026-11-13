---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: behaviour
id: A19
---
# A19 · Given a strict step with goldens

Given a strict step with goldens, when the chain runs end to end, then it commits red,
green, snap, polish and the step's done commit in that order, passes the chain gate and both
reviews with no finding, and the wrap-up marks the PR ready.
