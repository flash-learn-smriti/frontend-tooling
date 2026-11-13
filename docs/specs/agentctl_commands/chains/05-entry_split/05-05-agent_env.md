---
id: 05-05
title: "Agent env"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/agent_env.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/probe_context_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'const (IoFileStore|IoProcessControl)\(']
commit: "refactor(agentctl): the agent env and sandbox layout into agents/domain"
---
# 05-05 · Agent env

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

What an agent process inherits and its sandbox layout live in `agents/domain/agent_env.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/agents/domain/agent_env.dart`: `_passThrough`, `agentBaseEnv`, `sandboxLayout`, `writeSettings`, bodies unchanged (`agentBaseEnv` keeps reading `Platform.environment`: D2). It imports `orchestrator/agent_settings.dart` (legacy) and no `data/` file.
- `lib/src/orchestrator/entry.dart`: delete them and import the new file.
- Repoint `lib/agentctl.dart` (`sandboxLayout`), `lib/src/commands/probe_context.dart` (`writeSettings`, `sandboxLayout`, `agentBaseEnv`) and the tests — import-only.

## Don't

- Don't change the pass-through keys or the layout's paths.
