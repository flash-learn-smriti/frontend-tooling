---
id: 03-04
title: "Ladder"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/ladder.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/chain/presentation/agents/ladder_attempt.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/ladder_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): Ladder out of the chain run"
---
# 03-04 · Ladder

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`Ladder` holds `climb` and the dispute key; `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `lib/src/chain/presentation/agents/ladder.dart`: `class Ladder with RunAccess`, `@LazySingleton(scope: 'run')`, holding `climb` and the dispute key moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `attempts`, `arbiter`, `budgetGuard` and `agents`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final ladder = Ladder(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `ladder.`.
- `lib/src/chain/presentation/agents/ladder_attempt.dart`: `class LadderAttempt with RunAccess`, `@LazySingleton(scope: 'run')`, holding `attempt` and `passed` (today `_attempt`, `_passed`), taking `agents`, `gateRunner` and `budgetGuard`; `Ladder` calls it as `attempts.`. Both files at or under 400 lines (the moved code is about 364).
- Move 'a failed gate climbs the ladder and records the rung that passed', 'a failed gate is retried by a fresh session with the failure and the work so far', 'five failed rungs halt with a report and label the PR' and groups 'the ladder', 'a gate dispute from a non-implementer' to `test/chain/presentation/agents/ladder_test.dart`.

## Don't

- Don't change a rung decision, the no-progress fingerprint, the stuck count or the `lastAgent` resets.
- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
