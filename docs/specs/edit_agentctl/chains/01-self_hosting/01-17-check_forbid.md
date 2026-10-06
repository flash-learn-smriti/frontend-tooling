---
id: 01-17
title: "check reads the trusted forbid_global"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D30]
read: ["tool/agentctl/lib/src/commands/orchestrator_gates.dart"]
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/agentctl.dart
tests:
  - file: tool/agentctl/test/check_gate_test.dart
    cases:
      - "check with --config reads forbid_global from that file, not the worktree (A31)"
      - "check under the flag fails when the --config file is missing (A31)"
      - "(guard) check without --config reads the worktree config.yaml (A28)"
passes_at_red: ["(guard) check without --config reads the worktree config.yaml (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/check_gate_test.dart"]
forbid: []
commit: "feat(agentctl): check reads the trusted forbid_global"
---
# 01-17 · check reads the trusted forbid_global

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/trusted_root|trusted root]].

## Goal

An agent cannot loosen `forbid_global` for its own [[specs/edit_agentctl/notes/self_hosting|self hosting]] step.

## Do

- `check` takes `--config <path>`; `ForbidRule.load` reads it; with `AGENT_SELF_HOSTING=1` and no readable file the gate fails (`problems`, not a crash).
- The orchestrator passes `--config <binDir>/config.yaml` to every `check` under the flag (`run_chain.dart` gate args — one line).

## Don't

- Don't make an absent `forbid_global` mean "no rules" under the flag.
