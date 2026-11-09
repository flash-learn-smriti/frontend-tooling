---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D7
---
# D7 · Tests reach the run

Through `test/support/chain_run_harness.dart`. Moved tests keep driving `chainRun(…).run()`; `ChainRun` keeps one-line forwards for the members tests and `entry.dart` call (`preflight`, `reportHalt`, `syncGitHub`, `recordInterrupt`, `reconcileLedger`, `resolveDependencies`, `ledger`, `restartCode`, `infraCode`). (user: harness; planner: the forwards, since no test calls an inner method)
