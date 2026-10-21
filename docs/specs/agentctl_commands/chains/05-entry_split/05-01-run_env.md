---
id: 05-01
title: "commonEnv into the chain domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D10, D16, D23]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/run_env.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/chain/presentation/run/committer_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): commonEnv into chain/domain, ending the entry import cycle"
---
# 05-01 · commonEnv into the chain domain

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`commonEnv` lives in `chain/domain/run_env.dart`, so `committer.dart` no longer imports `entry.dart` and the cycle entry → chain run → committer → entry is gone (A1).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.70.0` → `0.71.0` (this chain's only bump).
- `lib/src/chain/domain/run_env.dart`: `commonEnv`, body unchanged; it imports nothing of `presentation/` or `data/`.
- `lib/src/orchestrator/entry.dart`: delete it and import the new file.
- `lib/src/chain/presentation/run/committer.dart`: replace `import 'package:agentctl/src/orchestrator/entry.dart' show commonEnv;` with the `run_env.dart` import (import-only). Repoint `test/orchestrator_units_test.dart`.

## Don't

- Don't change a key or value `commonEnv` produces.
