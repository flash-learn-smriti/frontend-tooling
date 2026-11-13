---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GhCli

Today's `gh`-backed `GitHub` implementation (about 600 lines).

Where it lives: `tool/agentctl/lib/src/orchestrator/github.dart`, `class GhCli implements GitHub`.

## Facts

- Its issue half moves to `GitHubIssues` (05-02), the rest to `GitHubRepository` (05-03) ([[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]); `GhCli` forwards meanwhile.
- From 05-05 it is a constructor shim `class GhCli extends GitHubRepository`; deleted in 07-08 once the entry points resolve the adapter.

## Decisions

D10.
