---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A7
---
# A7 · Given configureDependencies(GetIt.asNewInstance()) and a run scope

Given `configureDependencies(GetIt.asNewInstance())` and a run scope pushed with a `Workspace`, an `InfraRetry`, `StatePaths` and a `Ledger`, when the interfaces are resolved, then each is its `data/` implementation, and the `Ledger` is the one instance the scope holds; popping the scope removes them.
