---
id: 06-01
title: "HaltReporter"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/halt_reporter.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/halt_reporter_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): HaltReporter out of the chain run"
---
# 06-01 · HaltReporter

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`HaltReporter` holds `reportHalt`, `infraHalt`, `crashHalt` and `recordInterrupt` (today `_infraHalt`, `_crashHalt`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.64.0` → `0.65.0` (first step of chain 06; no later step of the chain changes it).
- `lib/src/chain/presentation/run/halt_reporter.dart`: `class HaltReporter with RunAccess`, `@LazySingleton(scope: 'run')`, holding `reportHalt`, `infraHalt`, `crashHalt` and `recordInterrupt` (today `_infraHalt`, `_crashHalt`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and `support`, `records` and `reporter`. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final haltReporter = HaltReporter(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `haltReporter.`.
- `ChainRun` keeps `Future<void> reportHalt(Halt h) => haltReporter.reportHalt(h);` and `void recordInterrupt() => haltReporter.recordInterrupt();` (tests and `entry.dart` call them); `_run` uses `haltReporter.infraHalt` / `crashHalt`.
- Move groups 'infrastructure failures', 'what a halt report carries' and the test 'an interrupt is recorded and leaves the in-progress record' to `test/chain/presentation/run/halt_reporter_test.dart`.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
