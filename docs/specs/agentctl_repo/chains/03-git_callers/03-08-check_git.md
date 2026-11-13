---
id: 03-08
title: "Check, quick and the chain gate on the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19]
read: []
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/src/diff_coverage.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/check_gate_test.dart test/diff_coverage_test.dart test/gate_cache_test.dart test/quick_gate_test.dart test/workspace_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): check, quick and the chain gate on the git repository"
---
# 03-08 · Check, quick and the chain gate on the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The orchestrator gates and diff coverage build no `Git`.

## Do

- `snapshotAt`, `workspaceGate` and `quick` take a `GitRepositoryInterface git` parameter instead of building `Git(ws)`; `check` and `_refactorVerdict` use `ctx.gitRepository`; calls fold with `.orThrow()`.
- `changedLines` in `diff_coverage.dart` takes `GitRepositoryInterface git` instead of a `Workspace`-built `Git`.
- `lib/agentctl.dart` passes `getIt<GitRepositoryInterface>()`; tests pass a `GitRepository` (setup only).

## Don't

- Don't change any verdict, data key or summary text.
