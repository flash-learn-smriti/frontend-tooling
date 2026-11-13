---
id: 07-06
title: "The root comes from topLevel; Workspace.discover deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D22]
read: []
files:
  - tool/agentctl/lib/src/workspace.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/chain/presentation/run/run_config.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): find the root through the git port"
---
# 07-06 · The root comes from topLevel; Workspace.discover deleted

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/file_store|FileStore]].

## Goal

`agentctl` finds its root by asking the git port (D22); `topicRoot` is handed a `GitFor` for 07-07.

## Do

- `workspace.dart`: delete `Workspace.discover`.
- `lib/agentctl.dart`: `final ws = Workspace(await GitRepository(Workspace('.', shell, files: files), InfraRetry()).topLevel().orThrow(), shell, files: files);` with today's shell and the container's `FileStore`; the `not inside a git repository` JSON error and exit 2 stay (A10).
- `run_config.dart`: `topicRoot` takes `required GitFor gitFor` (unused until 07-07); `lib/agentctl.dart` passes `(w) => GitRepository(w, InfraRetry())`.
- `test/trusted_root_test.dart`: its `topicRoot` calls pass `gitFor: (w) => GitRepository(w, InfraRetry(clock: const SystemClock()))`.

## Don't

- Don't use `Directory.current` (direct I/O).
- Don't resolve `RepoFor` before it is registered.
