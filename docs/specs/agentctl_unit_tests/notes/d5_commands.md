---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D5
---
# D5 · Commands

Only commands with logic reachable without a lib change get unit tests: run-chain's argument checks, chain-gate's `--base`, progress's chain number, publish-milestone without a board config, dev-env, estimates (A18). `status`, `restack`, `feature-run`, `feature-start`, `feature-finish`, `rollback` and the gate commands' report names need a lib change and stay out. *(user; the list: planner)*
