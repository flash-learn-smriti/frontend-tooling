---
id: 07-01
title: "topLevel, mainWorktree, commonDir, configValue"
packages: [tool/agentctl]
tdd: strict
version: 0.90.7
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/repositories/git_repository_interface.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // lib/src/workspace/domain/repositories/git_repository_interface.dart — each also overridden in
  // lib/src/workspace/data/repositories/git_repository.dart, throwing UnimplementedError('tdd-stub')
  Future<Either<Failure, String>> topLevel();
  Future<Either<Failure, String?>> mainWorktree();
  Future<Either<Failure, String>> commonDir();
  Future<Either<Failure, String?>> configValue(String key);
  typedef GitFor = GitRepositoryInterface Function(Workspace ws);
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
    cases:
      - "topLevel answers the repository root (A7)"
      - "topLevel outside a repository is a gate failure saying not inside a git repository (A7)"
      - "mainWorktree from a linked worktree answers the main checkout (A9)"
      - "commonDir from a linked worktree answers the main checkout's git dir (A9)"
      - "configValue answers a set key (A9)"
      - "configValue answers null for an unset key (A9)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/data/repositories/git_repository_refs_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): git top level, worktrees and config"
---
# 07-01 · topLevel, mainWorktree, commonDir, configValue

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_repository|GitRepository]].

## Goal

The git port answers the root, the main worktree, the common dir and a config value (A7, A9).

## Do

- The interface: the four methods, as the note's table gives them, plus `typedef GitFor`.
- `GitRepository`: each runs exactly the argv of the table through `ws.git`.
- `test/workspace/data/repositories/git_repository_refs_test.dart`: the cases below; the worktree cases add one with `git worktree add --detach`, as `test/trusted_root_test.dart` does.

## Don't

- Don't migrate a caller yet.
