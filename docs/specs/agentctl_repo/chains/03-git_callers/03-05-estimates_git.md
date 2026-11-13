---
id: 03-05
title: "Estimates and halt memory on the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19]
read: []
files:
  - tool/agentctl/lib/src/estimates.dart
  - tool/agentctl/lib/src/orchestrator/halt_memory.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/estimates_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): estimates and halt memory on the git repository"
---
# 03-05 · Estimates and halt memory on the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The two remaining `repo.git` readers outside the gates use the git repository.

## Do

- `featureStartedAt` uses `repo.gitRepository.out([...]).orThrow()`.
- `halt_memory.dart` reads `head` and its tree hash through the `Repo`'s `gitRepository` (`head()`, `out`/`run`) instead of `repo.git` and raw `ws.git`; where `_treeHash` only has a `Workspace`, pass it the `GitRepositoryInterface`.

## Don't

- Don't change `HaltRecord`'s fields or file format (follow-up feature).
