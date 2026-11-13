---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# GitHub

The legacy typedef `typedef GitHub = GitHubRepositoryInterface;` in
`tool/agentctl/lib/src/orchestrator/github.dart`. Its users name the
[[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]] instead
(03-03 … 04-03), and 04-03 deletes it with the file.

## Facts

- Seventeen hand-written lib files and two test files use it; the generated container names it too.

## Decisions

D16.
