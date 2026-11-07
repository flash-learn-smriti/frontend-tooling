---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# GitRepository

The git adapter behind [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]].

Where it lives: `tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart`
(`part` `git_repository_remote.dart`); `GitRepository(Workspace ws, InfraRetry retry)`.

## Facts

- `@Injectable(as: GitRepositoryInterface)`; the container resolves it only inside a run scope.
- Constructed only where the construction rule allows: `data/`, `core/di/`, `lib/agentctl.dart`
  (and `orchestrator/entry.dart` until 20-02).
- Tests build it over `Fixture.create()` (`test/_fixture.dart`) with an `InfraRetry`.

## Decisions

D10, D22.
