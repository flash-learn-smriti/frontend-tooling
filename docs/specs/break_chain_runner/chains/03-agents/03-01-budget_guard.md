---
id: 03-01
title: "BudgetGuard"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D9, D10, D16, D21]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/budget_guard.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/budget_guard_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): BudgetGuard out of the chain run"
---
# 03-01 · BudgetGuard

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/collaborators|collaborators]] · [[specs/break_chain_runner/notes/move_rules|move rules]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`BudgetGuard` holds `checkBudget`, `tokenBudget` (static) with `budgetFactor`, `runs`, `spent`, `tooBig` and `reconcileLedger` (today `_checkBudget`, `_runs`, `_spent`, `_tooBig`); `ChainRun` builds it and calls it (A1, A3).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.61.0` → `0.62.0` (first step of chain 03; no later step of the chain changes it).
- `lib/src/chain/presentation/agents/budget_guard.dart`: `class BudgetGuard with RunAccess`, `@LazySingleton(scope: 'run')`, holding `checkBudget`, `tokenBudget` (static) with `budgetFactor`, `runs`, `spent`, `tooBig` and `reconcileLedger` (today `_checkBudget`, `_runs`, `_spent`, `_tooBig`) moved from `ChainRun` with the private constants they use (see the [[specs/break_chain_runner/notes/collaborators|collaborators]] row). Its constructor takes `ctx`, `store`, the adapters the moved bodies use, and no collaborator. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- `run_chain.dart`: delete the moved members; add `late final budgetGuard = BudgetGuard(…)` built from `ChainRun`'s fields, and point every remaining caller (in `ChainRun` and in earlier collaborators) at `budgetGuard.`.
- `tokenBudget` takes `required FileStore files` instead of today's `const IoFileStore()` default (a presentation file cannot import `workspace/data/`); `checkBudget` passes `ws.files`. `ChainRun` keeps `void reconcileLedger() => budgetGuard.reconcileLedger();`.
- Move groups 'per-run budgets', 'the token budget' and 'state files that survive a crash' to `test/chain/presentation/agents/budget_guard_test.dart`, and the case 'the token budget is 10 × the median, from two chains on' of `orchestrator_units_test.dart` there too, calling `BudgetGuard.tokenBudget(…, files: const IoFileStore())`. In `test/chain/domain/chain_titles_test.dart` the `ChainRun.tokenBudget(…)` call becomes the same `BudgetGuard.tokenBudget(…, files: const IoFileStore())`, importing `budget_guard.dart` and `io_file_store.dart` instead of `run_chain.dart`; `orchestrator_units_test.dart` deletes its now unused `run_chain.dart` import.

## Don't

- Don't change a moved body beyond the edits [[specs/break_chain_runner/notes/move_rules|move rules]] allow, and don't reorder, merge or reword any log line, ledger row, commit subject or halt text.
- Don't leave a delegate method on `ChainRun` for a moved member, and don't let the new class call back into `ChainRun`.
- Don't rename, merge, split or edit a test case you move; only its imports and harness call may change.
