---
id: 07-05
title: "ChainRun moves to the chain area"
packages: [tool/agentctl]
tdd: refactor
decisions: [D2, D16, D18]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/chain_run.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart"
forbid: ['\bprint\(', 'import ''[^'']*/(workspace|agents|gates|github)/data/']
commit: "refactor(agentctl): ChainRun moves to the chain area"
---
# 07-05 · ChainRun moves to the chain area

Part of [[specs/break_chain_runner/plan|plan]] · [[specs/break_chain_runner/notes/chain_run|ChainRun]] · [[specs/break_chain_runner/notes/refactor_verify|refactor verify]].

## Goal

`ChainRun` lives in `lib/src/chain/presentation/chain_run.dart` at 400 lines or fewer; `run_chain.dart` is an export shim off the allowlist (A2).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (this chain's first step bumped it).
- `chain/presentation/chain_run.dart`: `ChainRun` and whatever is left of `run_chain.dart` moved word for word (relative imports adjusted); commit the regenerated `lib/src/core/di/injection.config.dart`. It must be 400 lines or fewer.
- `run_chain.dart`: only `export` lines for `chain_run.dart` and `chain_titles.dart`, so its remaining importers (`entry.dart`, `agentctl.dart`, `stack.dart`) compile.
- `line_cap.dart`: no entry for `run_chain.dart` (delete it if a previous step didn't).
- Rename `test/run_chain_test.dart` to `test/chain/presentation/chain_run_test.dart` (content unchanged but imports).

## Don't

- Don't add `chain_run.dart` to `lineCapAllowlist`: if it is over 400 lines, a collaborator was left behind — halt rather than allowlist it.
- Don't repoint `entry.dart`, `agentctl.dart` or `stack.dart` yet (07-06).
