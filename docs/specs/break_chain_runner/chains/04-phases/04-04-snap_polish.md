---
id: 04-04
title: "SnapPhase and PolishPhase"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D5, D9, D10, D16, D29]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/snap_phase.dart
  - tool/agentctl/lib/src/chain/presentation/phases/polish_phase.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/phases/snap_phase_test.dart test/chain/presentation/phases/polish_phase_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): SnapPhase and PolishPhase out of the chain run"
---
# 04-04 · SnapPhase and PolishPhase

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]] · [[specs/break_chain_runner/notes/phase|Phase]].

## Goal

`SnapPhase` and `PolishPhase` hold `phaseSnap` and `phasePolish`; `ChainRun` builds and calls them (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `snap_phase.dart`: `class SnapPhase with RunAccess implements Phase` (order 30, applies `s.goldens.isNotEmpty`, done `has('snap', step: s.id)`, `run` is `phaseSnap` and ignores `gateFirst`); `polish_phase.dart`: `PolishPhase` (order 40, applies always, done `has('polish', step: s.id)`, `run` is `phasePolish`). Both `@LazySingleton(as: Phase, scope: 'run')` taking `ctx`, `store`, the adapters their bodies use and `support`, `committer`, `gateRunner` (polish also `ladder`); commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete both methods; `late final snap = SnapPhase(…)`, `late final polish = PolishPhase(…)`; `runStep` calls them.
- Move group 'a step that declares goldens' (with `_SpyFileStore`) to `test/chain/presentation/phases/snap_phase_test.dart` and group 'polish' to `test/chain/presentation/phases/polish_phase_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
