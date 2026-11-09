---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D11
---
# D11 · Container

Adapters register by annotation; a run scope (`pushRunScope`) holds `Workspace`, `Shell`, a lazily built `InfraRetry`, `StatePaths` and the `Ledger`; `lib/agentctl.dart` `run` and `entry.dart` `_runChain` configure, push, resolve and pop. *(planner)*
