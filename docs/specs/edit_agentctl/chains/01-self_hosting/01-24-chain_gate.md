---
id: 01-24
title: "chain gate covers agentctl"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D14]
read: ["tool/agentctl/lib/src/commands/orchestrator_gates.dart"]
files:
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
tests:
  - file: tool/agentctl/test/workspace_gate_test.dart
    cases:
      - "the chain gate runs analyze and the full dart test in tool/agentctl when the chain changed it (A21)"
      - "the chain gate skips tool/agentctl when the chain did not change it (A21)"
      - "an agentctl failure under the flag is reported under its package for the fixer (A21)"
      - "an agentctl failure without the flag halts the chain (A21)"
exemplar: tool/agentctl/test/workspace_gate_test.dart
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace_gate_test.dart"]
forbid: []
commit: "feat(agentctl): chain gate covers agentctl"
---
# 01-24 · chain gate covers agentctl

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Goal

A chain that changed agentctl ends with its whole suite green: the [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Do

- `workspaceGate`: when `changesSince(chain base)` has a path under `tool/agentctl/`, run `dart analyze --fatal-infos` and `runPackageTests` there (gate-cache keyed like the others); a failure lands in the per-package failure list.
- `run_chain.dart`: a `tool/agentctl` failure without the flag is human-only (no agent can write it) → halt.
- Keep `testPackages`' doc comment true; diff coverage untouched.

## Don't

- Don't add `tool/agentctl` to diff coverage.
