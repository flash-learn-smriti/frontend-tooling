---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D2
---
# D2 · Unit mode

The unit tests are `tdd: characterize`, not `strict` as the requirement said: the code exists, so a case cannot fail on a stub. Each step changes no `lib/` file; a failing case is a finding and halts. *(planner; the user did not object)*
