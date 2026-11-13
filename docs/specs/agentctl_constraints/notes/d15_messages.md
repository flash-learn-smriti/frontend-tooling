---
tags:
  - spec-note
topic: agentctl_constraints
kind: decision
id: D15
---
# D15 · messages

The new plan-check texts are fixed in A2 and A3. Two old texts change because they are no longer true: `only add: and remove: lists of strings` becomes `only add:, remove: and upgrade: lists of strings`, and `changing a constraint is out of scope` becomes `change its constraint with upgrade:`. The existing cases asserting them are rewritten in 01-02 and 01-05. *(planner)*
