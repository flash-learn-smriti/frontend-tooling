---
id: 07-06
title: "The last importers of run_chain.dart repointed"
packages: [tool/agentctl]
tdd: refactor
decisions: [D2]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/orchestrator/stack.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/stack_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run_chain.dart has no importers"
---
# 07-06 · The last importers of run_chain.dart repointed

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

No `lib/` file imports `run_chain.dart` (A2).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `entry.dart` and `lib/agentctl.dart`: import `chain/presentation/chain_run.dart` instead of `run_chain.dart` (same `show`).
- `stack.dart`: import `ChainRun` from `chain_run.dart` and `chainIssueTitle`, `featureIssueNumber` from `chain/domain/chain_titles.dart`.
- Tests that still import `run_chain.dart` (`agentctl_codegen_test.dart`, `chain_run_test.dart`, any slice) import the new paths.

## Don't

- Don't change anything but import lines.
