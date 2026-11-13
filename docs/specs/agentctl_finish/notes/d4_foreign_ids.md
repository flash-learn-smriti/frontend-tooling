---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D4
---
# D4 · Foreign ids are edited by hand

The 22 `cites A<n>` issues left after migrating `agentctl_unit_tests` (20), `agentctl_commands` (1) and `break_chain_runner` (1) are other specs' ids inside quoted test names. `migrate-notes` reports them and exits 1; in chain 02 the human deletes the foreign `(A<n>)` from those names and re-runs. `citedExamples` is not changed: a step's own `tests:` cases cite their ids inside quotes. (user)
