---
id: 05-01
title: "ChainGate"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/chain_gate.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/gates/chain_gate_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): ChainGate out of the chain run"
---
# 05-01 · ChainGate

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`ChainGate` holds `runChainGate`, `runBench`, `greenOrFix`, `_onlyTestsFail` and `_fixPackages` (today `_greenOrFix`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.63.0` → `0.64.0` (first step of chain 05; no later step of the chain changes it).
- `lib/src/chain/presentation/gates/chain_gate.dart`: `class ChainGate with RunAccess`, `@LazySingleton(scope: 'run')`, holding `runChainGate`, `runBench`, `greenOrFix`, `_onlyTestsFail` and `_fixPackages` (today `_greenOrFix`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `ladder`, `gateRunner`, `committer`, `support` and `lessons`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final chainGate = ChainGate(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `chainGate.`.
- Move 'a run has no goal gate: the chain gate is the only workspace gate', 'a chain gate red only in tests gets one scoped fixer per failing package' and group 'the chain gate and its cache' to `test/chain/presentation/gates/chain_gate_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
