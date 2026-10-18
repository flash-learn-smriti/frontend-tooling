---
id: 06-03
title: "Preflight"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16, D18]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/preflight.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/preflight_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Preflight out of the chain run"
---
# 06-03 · Preflight

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`Preflight` holds `preflight`, `_checkHaltMemory`, `_hasStepCommits`, `_agentctlCode` and the exception `_HaltRepeated` (public `HaltRepeated` in the same file); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/run/preflight.dart`: `class Preflight with RunAccess`, `@LazySingleton(scope: 'run')`, holding `preflight`, `_checkHaltMemory`, `_hasStepCommits`, `_agentctlCode` and the exception `_HaltRepeated` (public `HaltRepeated` in the same file) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `support`, `committer`, `dependencies` and `reporter`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final preflighter = Preflight(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `preflighter.`.
- `ChainRun` keeps `Future<bool> preflight() => preflighter.preflight();`; `_run` catches `HaltRepeated`. If `run_chain.dart` is now 400 lines or fewer, delete its entry in `lineCapAllowlist` (`line_cap.dart`), else leave it (a stale entry fails `structure_test`).
- Move 'run-chain refuses a human chain before any branch, PR or commit (A7)', 'preflight asks GitHub for the chain PRs once', 'uncommitted changes without an interrupted phase stop preflight' and groups 'stacked chains', 'halt memory' to `test/chain/presentation/run/preflight_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
