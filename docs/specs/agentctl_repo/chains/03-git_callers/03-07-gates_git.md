---
id: 03-07
title: "Red, green and snap on the git repository"
packages: [tool/agentctl]
tdd: refactor
decisions: [D4, D7, D19]
read: []
files:
  - tool/agentctl/lib/src/commands/green.dart
  - tool/agentctl/lib/src/commands/red.dart
  - tool/agentctl/lib/src/commands/snap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart test/red_gate_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): red, green and snap on the git repository"
---
# 03-07 · Red, green and snap on the git repository

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_repo/notes/failure_bridge|failure bridge]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

Three gates read changes through `ctx.gitRepository`.

## Do

- `ctx.git.<x>(...)` becomes `ctx.gitRepository.<x>(...).orThrow()` in the three files.
- Gate JSON, summaries and exit codes stay byte for byte.

## Don't

- Don't change what the gates check.
