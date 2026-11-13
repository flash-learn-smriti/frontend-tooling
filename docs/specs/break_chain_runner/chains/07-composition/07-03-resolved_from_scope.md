---
id: 07-03
title: "entry.dart and the harness resolve ChainRun"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D7, D10, D18]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_codegen_test.dart test/chain/presentation/run/committer_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the chain run resolved from the run scope"
---
# 07-03 · entry.dart and the harness resolve ChainRun

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/run_scope|run scope]] · [[specs/break_chain_runner/notes/chain_run_harness|harness]] · [[specs/break_chain_runner/notes/run_context|RunContext]] · [[specs/break_chain_runner/notes/run_state|RunState]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`entry.dart` and the test harness build the run scope and resolve `ChainRun` from it; `ChainRun.standalone` is gone (A3, A5, A6).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `entry.dart` `_runChain`: inside `withRunScope`'s body build the `RunContext` and the initial `RunState` from today's values and call `pushChainRunScope(getIt, …)` with the adapters it builds today (`RedactingGitHub`, `Repo`, `ClaudeCli`, `SandboxedGates`, `RunShLauncher`, `StatusFile`); `final run = getIt<ChainRun>();`. Exit codes and `runInterruptible` stay.
- `test/support/chain_run_harness.dart`: `chainRunScope(f, paths, {…})` builds `GetIt.asNewInstance()`, `configureDependencies`, `pushRunScope`, `pushChainRunScope` with the fakes and returns the `GetIt`; `chainRun(…)` returns `chainRunScope(…)<ChainRun>()` with today's parameters plus named overrides for what direct builds pass ([[specs/break_chain_runner/notes/chain_run_harness|harness]]).
- Every direct `ChainRun.standalone(` (the six sites 07-02 lists) uses `chainRun(…)` with overrides instead. The harness registers the `StatusFile` `ChainRun` defaults to today (its `onWrite` calls `InProgress.refresh` without `clock:`), and the harness's `gitFor(ws)` as `git`.
- `run_chain.dart`: delete `ChainRun.standalone`. If `run_chain.dart` is now 400 lines or fewer, delete its `lineCapAllowlist` entry.

## Don't

- Don't construct `Repo`, `BoardRepository`, `ClaudeCli` or `RunShLauncher` outside `entry.dart` and the test harness (the construction rule).
- Don't change what `entry.dart` builds or its order before `withRunScope`; only the construction of `ChainRun` changes.
- Don't edit a test's assertions; only how its run is built.
