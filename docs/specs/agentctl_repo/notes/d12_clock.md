---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D12
---
# D12 · Clock

Our own `Clock` (`now`, `sleep`), no `package:clock`. It replaces time in `ChainRun`, `InfraRetry`, `StatusFile`, `Supervisor`/`IoProcessControl` and `ClaudeCli`; the other `DateTime.now()` calls (ledger, state files, locks, tracking, feature, deps, `agentctl.dart`, `entry.dart`'s status callback) go with the follow-up feature. Timers stay real. Test helpers that took `now`/`sleep` functions build a `FunctionClock` from them (`test/support/`), keeping each test's time semantics. *(planner, plan-critic)*
