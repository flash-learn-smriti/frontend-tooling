---
id: 03-09
title: "Polish and spec docs on the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19]
read: []
files:
  - tool/agentctl/lib/src/commands/polish.dart
  - tool/agentctl/lib/src/commands/spec_docs.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/polish_test.dart test/spec_docs_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): polish and spec docs on the git repository"
---
# 03-09 · Polish and spec docs on the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The last `Git` users go through the git repository.

## Do

- `polish.dart`: `ctx.git.addedLines` becomes `ctx.gitRepository.addedLines(...).orThrow()`.
- `newSpec` and `progress` in `spec_docs.dart` take `GitRepositoryInterface git` instead of building `Git(ws)`; the raw `ws.git` in `newSpec` becomes `git.run`/`git.out`; `lib/agentctl.dart` passes the run scope's.
- Tests pass a `GitRepository` (setup only).

## Don't

- Don't change the spec template or `progress` output.
