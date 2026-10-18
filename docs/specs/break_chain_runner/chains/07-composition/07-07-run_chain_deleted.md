---
id: 07-07
title: "run_chain.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D2, D8]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/AGENTS.md
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run_chain.dart deleted"
---
# 07-07 · run_chain.dart deleted

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/run_chain.dart` no longer exists and the package guide describes where the chain run lives (A2).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- Delete `lib/src/orchestrator/run_chain.dart`; nothing imports it (07-06).
- `tool/agentctl/AGENTS.md`, **Layout**: say that `chain/` holds the chain run — entities in `chain/domain/`, `ChainRun` and its collaborators in `chain/presentation/` (`run/`, `phases/`, `agents/`, `gates/`, `review/`, `report/`), phases added as one file with `@LazySingleton(as: Phase, scope: 'run')` — and that chain-run tests share `test/support/chain_run_harness.dart`.
- `structure_test.dart` passes: the file is gone, `lineCapAllowlist` has no entry for it.

## Don't

- Don't edit `test/core/layout/*_rules_test.dart`: their `run_chain.dart` strings are in-memory fixtures.
- Don't touch any other section of `AGENTS.md`.
