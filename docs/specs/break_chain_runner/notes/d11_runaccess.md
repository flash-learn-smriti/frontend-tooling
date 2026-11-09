---
tags:
  - spec-note
topic: break_chain_runner
kind: decision
id: D11
---
# D11 · RunAccess

A mixin over `ctx` and `store` exposing today's member names (private ones made public: `lastAgent`, `retryUnit`, `retryExhausted`, `haltStale`, `currentKey`, `interruptRecorded`, `pendingOverride`, `overrideReason`, `started`) plus `has`, `lastFor`, `nextUnit`, `trailersFor`, `inRunPackages`, `where` and the top-level `hasRed` (both needed before their users move); no getter for `ctx`'s two test hooks, which would clash with `ChainRun.resolveDependencies()`. *(planner, plan-critic)*
