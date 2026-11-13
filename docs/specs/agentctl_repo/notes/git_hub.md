---
tags:
  - spec-note
topic: agentctl_repo
kind: entity
---
# GitHub

Today's throwing interface of 27 GitHub operations.

Where it lives: `tool/agentctl/lib/src/orchestrator/github.dart`, `abstract interface class GitHub`.

## Facts

- Replaced by [[specs/agentctl_repo/notes/git_hub_repository_interface|GitHubRepositoryInterface]]; after 05-05 the name is `typedef GitHub = GitHubRepositoryInterface;` (`ponytail:`), so functions typed `GitHub` keep compiling until `agentctl_commands` moves them.
- Its call sites are folded with `.orThrow()` in 04-04 to 04-06 ([[specs/agentctl_repo/notes/additive_migration|additive migration]]).

## Decisions

D8, D9.
