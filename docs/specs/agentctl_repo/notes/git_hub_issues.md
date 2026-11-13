---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GitHubIssues

The issue, milestone, label and link half of the gh adapter.

Where it lives: `tool/agentctl/lib/src/github/data/repositories/github_issues.dart` (05-02).

## Facts

- `GitHubIssues(Workspace ws, InfraRetry retry)`, methods returning `Either` through `ghCommand` and the DTOs; `GitHubRepository` forwards to it ([[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]).

## Decisions

D10.
