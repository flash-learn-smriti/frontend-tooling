---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# Run scope

The container's second level: values only known at run time, registered on top of the
adapters `configureDependencies` registers, so injectable factories can resolve them.

Where it lives: `pushRunScope` in `tool/agentctl/lib/src/core/di/run_scope.dart`; the root
`configureDependencies(GetIt)` in `tool/agentctl/lib/src/core/di/injection.dart` (unchanged).

## Facts

- `void pushRunScope(GetIt getIt, {required Workspace ws, required InfraRetry Function() retry,
  StatePaths? paths, Ledger? ledger})` calls `getIt.pushNewScope(scopeName: 'run')` and
  registers `ws`, `ws.shell` (as `Shell`) and each non-null value as a singleton instance,
  and `retry` as a lazy singleton, so a command that never talks to GitHub never builds it. `getIt.popScope()` removes them.
- Adapters register themselves with annotations, never by editing the root:
  `@Injectable(as: GitRepositoryInterface)` on `GitRepository`, likewise `GitHubRepository` and
  `RunShLauncher`;
  `@LazySingleton(as: Clock)` on `SystemClock`, `@LazySingleton(as: ProcessControl)` on
  `IoProcessControl`. Constructor parameters are positional and required, so the generated
  factory resolves them (`Workspace`, `InfraRetry`, `Shell`, …) from the scope.
- After annotating, the implementer runs `dart run tool/agentctl/bin/agentctl.dart gen
  tool/agentctl` from the repo root; the generated config is committed, never hand-edited.
- The entry points, `run` in `lib/agentctl.dart` and `_runChain` in
  `lib/src/orchestrator/entry.dart`, are the composition points (D16): they call
  `configureDependencies(GetIt.instance)` (idempotent), push a run scope after the `Workspace`
  exists, resolve, and pop it in a `finally`.
- `BoardRepository` is not in the container: each command loads its own board config, so the
  entry points build it.
- `core/` imports `Shell` through the legacy `lib/src/shell.dart`, never `workspace/domain`.
- Tests resolve from `configureDependencies(GetIt.asNewInstance())`.
- `Repo` needs run-time closures (`log`, `record`, `read`), so the composition points build it
  and pass it down; a function that needs a `Repo` or a git for another worktree takes a
  `Repo Function(Workspace ws)` or `GitRepositoryInterface Function(Workspace ws)` parameter.

## Decisions

D11, D12, D16.
