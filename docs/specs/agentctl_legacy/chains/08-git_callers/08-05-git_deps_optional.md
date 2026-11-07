---
id: 08-05
title: "pubspecProblems and deps accept the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/commands/deps.dart
  - tool/agentctl/lib/src/gates/presentation/commands/deps_command.dart
  - tool/agentctl/lib/src/chain/presentation/step_deps.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/deps_test.dart test/chain/presentation/step_deps_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): deps accepts the git port"
---
# 08-05 · pubspecProblems and deps accept the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

The base pubspecs are read with `showFile` when a port is given (D14).

## Do

- `deps.dart`: `pubspecProblems` and `deps` take `GitRepositoryInterface? git`; `atBase` uses `(await git.showFile(base, rel)).getOrElse((_) => null)` when given, else today's call.
- `deps_command.dart` passes `GetIt.instance<GitRepositoryInterface>()`; `step_deps.dart` passes `repo.gitRepository`.

## Don't

- Don't make it required yet (08-06).
