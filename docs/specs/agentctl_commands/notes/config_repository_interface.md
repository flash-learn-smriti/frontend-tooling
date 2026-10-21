---
tags:
  - spec-note
topic: agentctl_commands
kind: component
---
# ConfigRepositoryInterface

The domain view of one `config.yaml`: `board()`, `budgets()`, `ladder()`, `forbidGlobal()`,
each an `Either<Failure, …>`.

Where it lives: `lib/src/workspace/domain/repositories/config_repository_interface.dart`.

## Facts

- What `ConfigFiles.at(path)` returns, and what `planIssues` (04-01, required from 04-06)
  takes as `config`.
- From 07-02, `lib/agentctl.dart` registers the setup's config (the topic root's under self
  hosting, else the workspace's) under this type in the run scope; commands read
  `GetIt.instance<ConfigRepositoryInterface>()` where their case read `config`.
- Unchanged by this feature.

## Decisions

D13, D17
