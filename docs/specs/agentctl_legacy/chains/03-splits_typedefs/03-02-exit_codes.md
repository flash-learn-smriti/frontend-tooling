---
id: 03-02
title: "ChainRun's exit codes into chain/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D18]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/exit_codes.dart
  - tool/agentctl/lib/src/chain/presentation/chain_run.dart
  - tool/agentctl/lib/src/orchestrator/stack.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/stack_test.dart test/feature_run_test.dart test/chain/presentation/chain_run_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): chain exit codes into chain/domain"
---
# 03-02 · ChainRun's exit codes into chain/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`stack.dart` reads the infra exit code from `chain/domain`, so it no longer imports `chain/presentation/chain_run.dart` and can move to `feature/domain` (D18).

## Do

- New `lib/src/chain/domain/exit_codes.dart`: `const chainRestartCode = 75;` and `const chainInfraCode = 3;`, carrying the doc comments of `ChainRun.restartCode` and `ChainRun.infraCode`.
- `chain_run.dart`: `static const restartCode = chainRestartCode;` and `static const infraCode = chainInfraCode;`, each with a one-line doc pointing at the constant.
- `stack.dart`: use `chainInfraCode` in the code and in the doc comment that names it; import `exit_codes.dart` instead of `chain_run.dart`.

## Don't

- Don't change either value.
- Don't touch the other users of `ChainRun.restartCode`.
