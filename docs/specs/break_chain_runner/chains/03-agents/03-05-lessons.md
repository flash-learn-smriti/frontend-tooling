---
id: 03-05
title: "Lessons"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16, D27, D31]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/lessons.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/lessons_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Lessons out of the chain run"
---
# 03-05 · Lessons

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`Lessons` holds `appendLessons`, `capLessons` and `forRole` (today `_lessons`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/agents/lessons.dart`: `class Lessons with RunAccess`, `@LazySingleton(scope: 'run')`, holding `appendLessons`, `capLessons` and `forRole` (today `_lessons`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `agents`, `records` and `support` (`support.date()`). Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final lessons = Lessons(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `lessons.`.
- Move the group 'lessons' nested in 'run telemetry' (with `seedDispute`, and a copy of `ledgerOf` if it uses it) to `test/chain/presentation/agents/lessons_test.dart` as a top-level group.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
