---
id: 02-02
title: "Committer"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/committer.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/committer_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Committer out of the chain run"
---
# 02-02 · Committer

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`Committer` holds `refreshCommits`, `chainBase`, `commitPhase` and its `_agentctlCodegen`; `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/run/committer.dart`: `class Committer with RunAccess`, `@LazySingleton(scope: 'run')`, holding `refreshCommits`, `chainBase`, `commitPhase` and its `_agentctlCodegen` moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and no collaborator. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final committer = Committer(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `committer.`.
- `entry.dart show commonEnv` moves with `_agentctlCodegen` into `committer.dart`; `run_chain.dart` drops the import if nothing else uses it.
- Move 'a clean run commits every phase boundary with trailers' and group 'the secret scan' to `test/chain/presentation/run/committer_test.dart`.

## Don't

- Don't move `has`, `lastFor`, `nextUnit` or `trailersFor`: they live in `RunAccess` (01-08).
- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
