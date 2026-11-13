---
tags:
  - spec-note
topic: break_chain_runner
kind: component
---
# Run scope

The GetIt scope named `run` that a chain run lives in. `pushRunScope` / `withRunScope` in
`tool/agentctl/lib/src/core/di/run_scope.dart`; the chain's own registrations in
`tool/agentctl/lib/src/chain/presentation/run/chain_run_scope.dart`.

## Facts

- Today `pushRunScope` calls `pushNewScope(scopeName: 'run')` and registers `Workspace`,
  `Shell`, `InfraRetry`, and `StatePaths` and `Ledger` when given. Callers: `entry.dart`
  (with paths and ledger) and `lib/agentctl.dart` (without).
- Collaborators are `@LazySingleton(scope: 'run')`, so the generator emits an
  `initRunScope()` extension on `GetIt` beside `init()`; 07-01 makes `pushRunScope` call
  `enableRegisteringMultipleInstancesOfOneType()` and then it instead of `pushNewScope`,
  then register its values (the generated scope init doesn't enable multiple registrations;
  only the root `init()` does).
- `pushChainRunScope(GetIt getIt, {required RunContext ctx, required RunState initial,
  required GitRepositoryInterface git, required GitHub github, required Repo repo, required AgentRunner runner, required Gates
  gates, required SandboxLauncher launcher, required StatusFile status, required Clock
  clock})` (07-02) registers `ctx`, `RunStateStore(initial)` and the adapters as singletons
  in the current (run) scope, and `StepPipeline` built with `getIt.getAll<Phase>()`. `core/` may not import an area, so it lives in `chain/`.
- `entry.dart` keeps building `Repo`, `BoardRepository`, `ClaudeCli`, `RunShLauncher` (the
  construction rule exempts it) and passes them in.
- `allowMultipleRegistrations: true` turns the generator's duplicate check off for the whole
  container; a `ponytail:` on `@InjectableInit` says so.

## Decisions

D3, D5
