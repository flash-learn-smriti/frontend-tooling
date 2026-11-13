---
id: 06-03
title: "Agent entities into the agents domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D22]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/claude.dart
  - tool/agentctl/lib/src/agents/domain/entities/agent_entities.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator_units_test.dart test/probe_context_test.dart test/supervision_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): agent entities into the agents domain"
---
# 06-03 · Agent entities into the agents domain

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]] · [[specs/agentctl_repo/notes/additive_migration|additive migration]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`AgentSpec` and a freezed `AgentOutcome` live in the agents domain ([[specs/agentctl_repo/notes/agent_runner|AgentRunner]]).

## Do

- Move `AgentSpec` (unchanged, hand-written `copyWith`, `resumed`, `args()`) and `AgentOutcome` to `lib/src/agents/domain/entities/agent_entities.dart`.
- `AgentOutcome` becomes freezed with the same named parameters, defaults and getters (`status`, `transient`), so every construction compiles as is.
- `orchestrator/claude.dart` `export`s them. Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't make `AgentSpec` freezed (D22).
- Don't move `AgentRunner` or `ClaudeCli` (06-06).
