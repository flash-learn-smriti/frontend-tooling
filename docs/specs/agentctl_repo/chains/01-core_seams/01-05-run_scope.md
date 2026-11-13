---
id: 01-05
title: "Run scope"
packages: [tool/agentctl]
tdd: strict
decisions: [D11]
read: []
files:
  - tool/agentctl/lib/src/core/di/run_scope.dart
stubs: |
  // tool/agentctl/lib/src/core/di/run_scope.dart
  void pushRunScope(GetIt getIt, {required Workspace ws, required InfraRetry Function() retry,
      StatePaths? paths, Ledger? ledger}) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/core/di/run_scope_test.dart
    cases:
      - "pushRunScope registers the workspace, its shell and a lazily built retry (A7)"
      - "pushRunScope registers paths and a ledger only when they are given (A7)"
      - "the ledger resolved twice is the instance the scope holds (A7)"
      - "popScope removes every run value (A7)"
      - "a second run scope shadows the first until it is popped (A7)"
exemplar: tool/agentctl/test/core/di/injection_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/di/run_scope_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): run scope for runtime values"
---
# 01-05 · Run scope

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/run_scope|run scope]].

## Goal

Values known only at run time can be registered on top of the adapters ([[specs/agentctl_repo/notes/run_scope|run scope]]).

## Do

- `pushRunScope` as the note says: `getIt.pushNewScope(scopeName: 'run')`, then `registerSingleton` for `ws`, `ws.shell` as `Shell` and `paths`/`ledger` when given, and `registerLazySingleton<InfraRetry>(retry)`, so a command that never talks to GitHub never builds it (a bad `budgets:` only matters to one that does).
- Imports `Workspace`, `Shell` (through the legacy `lib/src/shell.dart`), `InfraRetry`, `StatePaths`, `Ledger` from their legacy files: `core/` may import legacy files, never `workspace/domain`.
- Tests build a `Workspace` on a temp dir with `RecordingShell` from `test/_recording_shell.dart` (it moves in 01-06).

## Don't

- Don't edit `injection.dart` or call `pushRunScope` from an entry point yet (03-01, 03-02).
- Don't register anything else here.
