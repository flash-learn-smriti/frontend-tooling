---
id: 04-05
title: "CheckPhase"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D5, D9, D10, D16, D29]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/check_phase.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/phases/check_phase_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): CheckPhase out of the chain run"
---
# 04-05 · CheckPhase

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]] · [[specs/break_chain_runner/notes/phase|Phase]].

## Goal

`CheckPhase` holds `phaseCheck` as `run` with `_humanOnlyCheck`, implementing `Phase` (order 50, applies always, never done, ignores `gateFirst`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/phases/check_phase.dart`: `class CheckPhase with RunAccess implements Phase`, `@LazySingleton(as: Phase, scope: 'run')`, holding `phaseCheck` as `run` with `_humanOnlyCheck`, implementing `Phase` (order 50, applies always, never done, ignores `gateFirst`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `ladder`, `gateRunner`, `committer`, `support` and `reporter`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final check = CheckPhase(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `check.`.
- Move 'a red check gets the fixer and a check-fix commit', 'a check failure outside the step halts without an agent' and the `for` loop over `lost_cases` / `weakened_tests` to `test/chain/presentation/phases/check_phase_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
