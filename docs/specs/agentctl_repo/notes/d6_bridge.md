---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D6
---
# D6 · Bridge

`orThrow()` on `Either` and `Future<Either>`, and `fromThrown`, in `core/failure_bridge.dart`; `InfraRetry.runEither` retries a transient `Left` with today's delays. *(planner)*
