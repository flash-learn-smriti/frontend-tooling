---
id: 06-02
title: "WrapUp"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16, D31]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/wrap_up.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/wrap_up_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): WrapUp out of the chain run"
---
# 06-02 · WrapUp

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`WrapUp` holds `wrapUp`, `_finishOnGitHub`, `_writeRunNotes`, `_recordActuals`, `progressFor` and `narrative`; `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/run/wrap_up.dart`: `class WrapUp with RunAccess`, `@LazySingleton(scope: 'run')`, holding `wrapUp`, `_finishOnGitHub`, `_writeRunNotes`, `_recordActuals`, `progressFor` and `narrative` moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `agents`, `committer`, `support` (`date`), `records`, `reporter` and `lessons`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final wrap = WrapUp(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `wrap.`.
- Move 'wrap-up commits the run notes, halts of earlier runs included' and group 'run telemetry' (what 03-05 left of it) to `test/chain/presentation/run/wrap_up_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
