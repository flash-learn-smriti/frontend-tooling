---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GitRepository

The `data/` implementation of [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]].

Where it lives: `tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart` (02-02 to 02-05).

## Facts

- `GitRepository(Workspace ws, InfraRetry retry)`, `@Injectable(as: GitRepositoryInterface)` (02-05).
- Tests build it directly over a `Fixture` workspace; entry points resolve it from the run scope or build one per worktree in a `repoFor` closure (D16).

## Decisions

D3, D11, D16.
