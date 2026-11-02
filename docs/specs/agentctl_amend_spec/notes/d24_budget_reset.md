---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D24
---
# D24 · a human commit resets the phase budget

A run's commits carry their committer time (`%cI` in `commitsSince`'s log format only). `BudgetGuard.runs(key)` keeps the key's ledger rows whose `ts` is after the newest `human` commit of the key's step, so both the spent phase tokens and the overrun count restart after a human fix; with no such commit nothing changes. Tying the reset to the commit, not to a re-run, keeps a resumed run from resetting again. *(planner: the mechanism)* (user: the rule)
