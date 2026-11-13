---
id: 06-06
title: "AgentRunner and ClaudeCli into the agents area"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D7]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/claude.dart
  - tool/agentctl/lib/src/agents/domain/agent_runner.dart
  - tool/agentctl/lib/src/agents/data/claude_cli.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart test/probe_context_test.dart test/supervision_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): AgentRunner and ClaudeCli into the agents area"
---
# 06-06 · AgentRunner and ClaudeCli into the agents area

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

[[specs/agentctl_repo/notes/agent_runner|AgentRunner]] is a domain interface with `ClaudeCli` in `agents/data/`; `claude.dart` only re-exports.

## Do

- Move `AgentRunner` to `lib/src/agents/domain/agent_runner.dart` and `ClaudeCli` to `lib/src/agents/data/claude_cli.dart`, unchanged.
- `orchestrator/claude.dart` keeps only `export` lines.

## Don't

- Don't change `ClaudeCli`'s constructor (06-07).
