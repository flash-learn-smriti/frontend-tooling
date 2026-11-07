---
id: 08-02
title: "probe-context takes the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D23]
read: []
files:
  - tool/agentctl/lib/src/commands/probe_context.dart
  - tool/agentctl/lib/src/agents/presentation/commands/probe_context_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/probe_context_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): probe-context takes the git port"
---
# 08-02 · probe-context takes the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`probeContext` has a git port to hand `sandboxLayout` in 08-03.

## Do

- `probe_context.dart`: `probeContext` takes `required GitRepositoryInterface git` (unused until 08-03).
- `probe_context_command.dart`: `git: GetIt.instance<GitRepositoryInterface>()`.

## Don't

- Don't touch its other adapters (12-03).
