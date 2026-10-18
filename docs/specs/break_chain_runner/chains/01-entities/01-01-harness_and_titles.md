---
id: 01-01
title: "Chain run harness and chain titles"
packages: [tool/agentctl]
tdd: refactor
decisions: [D7, D16, D19, D26]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/chain_titles.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/domain/chain_titles_test.dart test/publish_plan_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): chain run harness and chain titles out"
---
# 01-01 · Chain run harness and chain titles

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/chain_run_harness|harness]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

The chain-run test harness is one shared file, and the chain-title helpers live in the chain domain (A1).

## Do

- `tool/agentctl/pubspec.yaml`: `version:` `0.59.*` → `0.60.0` (first step of chain 01; no later step of the chain changes it).
- `chain/domain/chain_titles.dart`: `chainIssueTitle`, `titleOfChain`, `featureIssueNumber` moved from the end of `run_chain.dart` unchanged, with their doc comments; `run_chain.dart` adds `export '../chain/domain/chain_titles.dart';` so `stack.dart`, `tracking.dart`, `feature.dart` and `pr_body.dart` compile unchanged.
- `test/support/chain_run_harness.dart` ([[specs/break_chain_runner/notes/chain_run_harness|harness]]): lines 48–324 of `test/run_chain_test.dart` (`FakeGates` … `chainCommits`) moved word for word with the imports they need; `run_chain_test.dart` imports it. `_SpyFileStore` stays in `run_chain_test.dart`.
- `agentctl_codegen_test.dart`, `trusted_root_test.dart`, `restack_test.dart`, `tracking_test.dart`, `publish_plan_test.dart`: replace `import 'run_chain_test.dart' show …` with `import 'support/chain_run_harness.dart' show …` (same names).
- Move the case 'feature issue number and chain issue titles' from `orchestrator_units_test.dart` group 'chain helpers' to `test/chain/domain/chain_titles_test.dart` (one group, the case word for word), importing `package:agentctl/src/chain/domain/chain_titles.dart` and `package:agentctl/src/orchestrator/run_chain.dart show ChainRun` (the case also asserts `ChainRun.tokenBudget`).

## Don't

- Don't rename any harness symbol, and don't change a helper's body or defaults.
- Don't move any test case of `run_chain_test.dart` in this step.
- Don't touch the importers of the chain-title helpers in `lib/` (06-04 and 07-06 repoint them).
