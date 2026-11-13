---
id: 07-01
title: "The run scope from the generated init"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D19]
read: []
files:
  - tool/agentctl/lib/src/core/di/run_scope.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/di/run_scope_test.dart test/core/di/injection_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): the run scope from the generated init"
---
# 07-01 · The run scope from the generated init

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/run_scope|run scope]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`pushRunScope` opens the `run` scope through the generated `initRunScope()`, so every annotated collaborator is registered in it ([[specs/break_chain_runner/notes/run_scope|run scope]]) (A5).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.65.0` → `0.66.0` (first step of chain 07; no later step of the chain changes it).
- `run_scope.dart`: `pushRunScope` calls `getIt.enableRegisteringMultipleInstancesOfOneType()` and then `getIt.initRunScope()` (generated beside `init()`; it does not enable multiple registrations itself, and `run_scope_test` calls `pushRunScope` without `configureDependencies`) instead of `pushNewScope(scopeName: 'run')`, then registers `Workspace`, `Shell`, `InfraRetry`, and `StatePaths` / `Ledger` when given, exactly as today. `withRunScope` pops as today.
- `test/core/di/run_scope_test.dart` keeps passing unchanged.

## Don't

- Don't register any chain-run value here: `core/` may not import an area (07-02's `pushChainRunScope` does).
- Don't change `lenientRetry` or `withRunScope`.
