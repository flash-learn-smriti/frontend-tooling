---
id: 04-03
title: "GreenPhase"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D5, D9, D10, D16, D29]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/phases/green_phase_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): GreenPhase out of the chain run"
---
# 04-03 · GreenPhase

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]] · [[specs/break_chain_runner/notes/phase|Phase]].

## Goal

`GreenPhase` holds `phaseGreen` as `run`, `redFix` and `openSpecDefect`, implementing `Phase` (order 20, applies `s.tdd != 'characterize'`, done `has('green', step: s.id)`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/phases/green_phase.dart`: `class GreenPhase with RunAccess implements Phase`, `@LazySingleton(as: Phase, scope: 'run')`, holding `phaseGreen` as `run`, `redFix` and `openSpecDefect`, implementing `Phase` (order 20, applies `s.tdd != 'characterize'`, done `has('green', step: s.id)`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `ladder`, `arbiter`, `committer`, `records` and `reporter`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final green = GreenPhase(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `green.`.
- Move 'a test dispute ruled test_wrong commits a red-fix, then green', 'a human fix after a halt re-runs that phase gate first' and group 'test disputes' to `test/chain/presentation/phases/green_phase_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
