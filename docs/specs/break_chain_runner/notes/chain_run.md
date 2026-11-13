---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# ChainRun

The chain driver. Today `ChainRun` in `tool/agentctl/lib/src/orchestrator/run_chain.dart`
(3935 lines, on `lineCapAllowlist`); at the end the run coordinator in
`tool/agentctl/lib/src/chain/presentation/chain_run.dart`, at or under 400 lines.

## Facts

- Built once, in `entry.dart` `_runChain` (inside `withRunScope`), and by the test harness's
  `chainRun(...)`; tests also build it directly at five sites of `run_chain_test.dart` and in
  `agentctl_codegen_test.dart`.
- Keeps, to the end: `run()`, `_run()` (preflight, the step loop, the chain gate, bench, the
  two reviews, the wrap-up, and the `on Halt` / `on InfraFailure` / `on GateError` /
  `on Object` dispatch), `restartCode = 75`, `infraCode = 3`, and one-line forwards for the
  members tests call: `preflight()`, `reportHalt(h)`, `syncGitHub(status)`,
  `recordInterrupt()`, `reconcileLedger()`, `resolveDependencies()`, `ledger`.
- Mixes in [[specs/break_chain_runner/notes/run_access|RunAccess]]; while the extraction chains run it keeps its
  constructor and builds each collaborator as a `late final` field
  ([[specs/break_chain_runner/notes/move_rules|move rules]]).
- Imports `entry.dart show commonEnv` today for `_agentctlCodegen`; that import moves with
  it to `Committer` in 02-02 (the cycle with `entry.dart` is left as is).

## Decisions

D2, D7, D10, D18
