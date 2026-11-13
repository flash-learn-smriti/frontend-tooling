---
id: 08-04
title: "sandboxLayout requires the git port"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/agents/domain/agent_env.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/self_hosting_paths_test.dart test/import_order_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): sandbox layout requires the git port"
---
# 08-04 · sandboxLayout requires the git port

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/git_repository_interface|GitRepositoryInterface]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No raw git call is left in `agent_env.dart` (requirement 6).

## Do

- `entry.dart` passes its `git` to `sandboxLayout`.
- `agent_env.dart`: `required GitRepositoryInterface git`; delete the `ws.git` fallback.

## Don't

- Don't change the sandbox's paths.
