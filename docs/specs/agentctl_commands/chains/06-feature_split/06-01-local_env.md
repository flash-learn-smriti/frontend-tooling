---
id: 06-01
title: "The feature area and local env"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D10, D16, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/domain/local_env.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/src/core/layout/layout_rules.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/placement_rules_test.dart test/core/layout/import_rules_test.dart test/orchestrator_units_test.dart test/secrets_test.dart test/tracking_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the feature area, with the local env paths and types"
---
# 06-01 · The feature area and local env

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`feature` is an area, and the lifecycle's shared types and env paths live in `feature/domain/local_env.dart`, ending the `feature → repo → secrets → feature` cycle (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.71.0` → `0.72.0` (this chain's only bump).
- `lib/src/core/layout/layout_rules.dart`: add `'feature'` to `areas`, after `'reporting'`.
- `lib/src/feature/domain/local_env.dart`: `Say`, `RepoFor`, `envDir`, `tlsDir`, `envGenerated`, `dummyEnv`, bodies unchanged.
- `lib/src/orchestrator/feature.dart`: delete them and import the new file.
- Repoint `lib/src/orchestrator/secrets.dart` (`envDir`, `tlsDir`), `lib/src/orchestrator/tracking.dart` (`RepoFor`), `lib/agentctl.dart` (`envDir`) and `test/orchestrator_units_test.dart` (`envDir`, `tlsDir`, `dummyEnv`) — import-only.

## Don't

- Don't change `dummyEnv`'s output or the env paths.
- Don't touch the other areas in `areas`, or `legacyFolders`.
