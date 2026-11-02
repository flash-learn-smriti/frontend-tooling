---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D19
---
# D19 · gate disputes are arbitrated

The red ladder (test-writer) and the check ladder (fixer) climb `arbitrated: true`, as green's does. A `test_dispute` goes to [[specs/agentctl_amend_spec/notes/gate_disputes|GateDisputes]] instead of the next rung, so two disputes in a row no longer halt there; `disputes_per_step` counts every dispute of the step, test or gate. A `spec_wrong` ruling goes through the amend sequence with no red-fix, and the same ladder climbs again gate first, so the gate judges the amended step before any agent runs. Any other ruling climbs again from the disputed rung with the ruling in its brief. Polish (lint-fixer) and the chain-gate fixers keep today's path. In 11 of 12 check-gate disputes of October the first agent named the exact plan fix, and the ladder still climbed to Opus before halting. (user)
