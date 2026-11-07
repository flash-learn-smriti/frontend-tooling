---
id: 08-03
title: "sandboxLayout accepts the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D14]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/agent_env.dart
  - tool/agentctl/lib/src/agents/presentation/commands/sandbox_settings_command.dart
  - tool/agentctl/lib/src/commands/probe_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): sandbox layout accepts the git port"
---
# 08-03 · sandboxLayout accepts the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`sandboxLayout` asks `commonDir()` when given a port (D14).

## Do

- `agent_env.dart`: `sandboxLayout(..., {GitRepositoryInterface? git, ...})`; with a port, the common dir is `(await git.commonDir()).getOrElse((_) => '')`; without one, today's `ws.git` call.
- `sandbox_settings_command.dart` passes `GetIt.instance<GitRepositoryInterface>()`; `probe_context.dart` passes its `git`.

## Don't

- Don't throw where today's code tolerated a failed `rev-parse`.
