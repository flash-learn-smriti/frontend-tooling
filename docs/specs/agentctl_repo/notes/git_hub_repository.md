---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# GitHubRepository

The `data/` implementation of [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]].

Where it lives: `tool/agentctl/lib/src/github/data/repositories/github_repository.dart` (05-03).

## Facts

- `GitHubRepository(Workspace ws, InfraRetry retry)`, `@Injectable(as: GitHubRepositoryInterface)`; PR, comment, review and reply methods, forwarding the issue half to `GitHubIssues`.
- Resolved by the entry points from 07-07, wrapped in `RedactingGitHub` for a chain run.

## Decisions

D10, D11.
