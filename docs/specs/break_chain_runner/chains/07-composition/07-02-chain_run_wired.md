---
id: 07-02
title: "ChainRun resolvable from the run scope"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D5, D10]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/chain_run_scope.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agentctl_codegen_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): ChainRun resolvable from the run scope"
---
# 07-02 · ChainRun resolvable from the run scope

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/run_scope|run scope]] · [[specs/break_chain_runner/notes/step_pipeline|StepPipeline]] · [[specs/break_chain_runner/notes/chain_run|ChainRun]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`ChainRun` can be resolved from the run scope with every collaborator injected; the hand wiring survives only in `ChainRun.standalone` (A5).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/presentation/run/chain_run_scope.dart`: `pushChainRunScope` with the [[specs/break_chain_runner/notes/run_scope|run scope]] note's signature; it also registers `StepPipeline` as a lazy singleton built with `phases: getIt.getAll<Phase>()`.
- `run_chain.dart`: `ChainRun` is `@LazySingleton(scope: 'run')` with an unnamed constructor taking `ctx`, `store`, the adapters `_run` uses and the collaborators it calls (`preflighter`, `pipeline`, `chainGate`, `review`, `wrap`, `haltReporter`, `budgetGuard`, `dependencies`, `reporter`, `support`), as `final` fields. Commit the regenerated `lib/src/core/di/injection.config.dart`.
- Today's parameter list becomes `factory ChainRun.standalone({…})`, holding the interim wiring (the `late final` collaborators become locals built in dependency order); `entry.dart`'s call, the harness's `chainRun` and every direct build switch from `ChainRun(` to `ChainRun.standalone(` — the only edit to them. The direct builds: `snap_phase_test.dart` (goldens group), `agent_launcher_test.dart` (usage-limit case), `gate_runner_test.dart` (watchdog group), `run_support_test.dart` (status file group), `halt_reporter_test.dart` (pub get retry case), `agentctl_codegen_test.dart`.

## Don't

- Don't resolve anything from the container in `entry.dart` yet (07-03).
- Don't change `run()` / `_run()` or the public forwards.
