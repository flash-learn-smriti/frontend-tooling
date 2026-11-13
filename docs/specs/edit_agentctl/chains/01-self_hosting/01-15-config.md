---
id: 01-15
title: "config from the trusted root"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D3]
read: ["tool/agentctl/lib/src/config.dart"]
files:
  - tool/agentctl/lib/src/config.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/agentctl.dart
tests:
  - file: tool/agentctl/test/trusted_root_test.dart
    cases:
      - "a self-hosted run loads budgets and the ladder from the trusted config.yaml (A6)"
      - "a self-hosted run checks its plan against the trusted budgets (A6)"
      - "feature-run under the flag reads the board config from the trusted root (A6)"
      - "(guard) without the flag config comes from the worktree (A28)"
passes_at_red: ["(guard) without the flag config comes from the worktree (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/trusted_root_test.dart"]
forbid: []
commit: "feat(agentctl): config from the trusted root"
---
# 01-15 · config from the trusted root

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

Under [[specs/edit_agentctl/notes/self_hosting|self hosting]] nothing an agent wrote in `config.yaml` steers the run.

## Do

- `config.dart`: `AgentctlConfig.load`, `Budgets.load`, `LadderConfig.load`, `ForbidRule.load` take an optional `String Function(String rel)? read` (default `ws.read`).
- `entry.dart`: pass `root.read` to the loads; [[specs/edit_agentctl/notes/chain_run|ChainRun]]'s `planIssues` call (`run_chain.dart:560`) gets the loaded `Budgets` instead of loading its own.
- `agentctl.dart`: the infra-retry budget (:130) and feature-run's board config (:185) load through a root resolved the same way.
- `briefs.dart:321` gets the budgets from its caller.

## Don't

- Don't change the config schema.
- Don't leave a run-path `Budgets.load(ws)` without a reader: grep for it.
