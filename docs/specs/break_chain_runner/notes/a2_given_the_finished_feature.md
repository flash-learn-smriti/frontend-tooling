---
tags:
  - spec-note
topic: break_chain_runner
kind: behaviour
id: A2
---
# A2 · Given the finished feature

Given the finished feature, when `test/structure_test.dart` runs, then
`lib/src/orchestrator/run_chain.dart` does not exist, `lineCapAllowlist` has no entry for
it, `lib/src/chain/presentation/chain_run.dart` and every other new file are at or under
400 lines, and the placement and import rules pass.
