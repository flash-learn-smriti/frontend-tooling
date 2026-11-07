---
id: 13-06
title: "sdk_manifest into workspace/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/sdk_manifest.dart
  - tool/agentctl/lib/src/orchestrator/sdk_manifest.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workspace/domain/sdk_manifest_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')orchestrator/sdk_manifest\.dart''']
commit: "refactor(agentctl): sdk_manifest into workspace/domain"
---
# 13-06 · sdk_manifest into workspace/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/orchestrator/sdk_manifest.dart` moves to `lib/src/workspace/domain/sdk_manifest.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/orchestrator/sdk_manifest.dart lib/src/workspace/domain/sdk_manifest.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/sdk_manifest_test.dart test/workspace/domain/sdk_manifest_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
