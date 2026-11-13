---
tags:
  - spec-note
topic: agentctl_commands
kind: term
---
# RepoFor

The factory the lifecycle code uses to get a `Repo` for a workspace:
`typedef RepoFor = Repo Function(Workspace w, {String Function(String rel)? read})`.

Where it lives: `lib/src/orchestrator/feature.dart` today; `lib/src/feature/domain/local_env.dart`
from 06-01.

## Facts

- `lib/agentctl.dart` builds the one instance (`repoFor`: `Repo(w, git: GitRepository(w,
  retry), read: read)`): only an entry point may construct `Repo` and `GitRepository`.
- From 07-02 it is registered in the run scope; the feature commands read
  `GetIt.instance<RepoFor>()` where their case used `repoFor`.
- `tracking.dart` (`ghSync`) keeps taking it as a parameter.

## Decisions

D13, D16
