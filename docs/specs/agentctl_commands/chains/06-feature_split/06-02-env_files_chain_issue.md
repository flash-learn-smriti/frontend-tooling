---
id: 06-02
title: "Env files and chain issues"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/local_env_files.dart
  - tool/agentctl/lib/src/feature/presentation/chain_issue.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/tracking_test.dart test/lifecycle_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): local env files and chain issues into feature/presentation"
---
# 06-02 · Env files and chain issues

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

Copying and checking the local env, and creating a chain issue, live in `feature/presentation/`, ending the `feature ↔ tracking` cycle (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/feature/presentation/local_env_files.dart`: `copyLocalEnv`, `writeDummyEnv`, `envCheck`, and `_copyDir` as `copyDir`, bodies unchanged.
- `lib/src/feature/presentation/chain_issue.dart`: `createChainIssue`, `_acceptanceFor`, `_Links`, bodies unchanged; `citedExamples` and `acceptanceLines` come from `plan/domain/spec_text.dart`.
- `lib/src/orchestrator/feature.dart`: delete them; `moveSpec` and `featureStart` import `local_env_files.dart` (`copyDir`, `copyLocalEnv`); `publishPlan` imports `chain_issue.dart`.
- Repoint `lib/src/orchestrator/tracking.dart` (`createChainIssue`), `lib/agentctl.dart` (`envCheck`, `writeDummyEnv`) and `test/orchestrator_units_test.dart` (`copyLocalEnv`, `writeDummyEnv`) — import-only.

## Don't

- Don't change an issue body, title or label, or which env files are copied.
