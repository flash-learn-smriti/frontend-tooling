---
id: 01-04
title: "dart_source into core"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D15]
read: []
files:
  - tool/agentctl/lib/src/core/dart_source.dart
  - tool/agentctl/lib/src/dart_source.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/dart_source_test.dart test/core/layout/import_rules_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): dart_source into core"
---
# 01-04 · dart_source into core

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`core/layout/` imports `isGenerated` and `stripComments` from `core/dart_source.dart`, not from a legacy file (D5).

## Do

- `git mv lib/src/dart_source.dart lib/src/core/dart_source.dart`, body unchanged.
- Repoint every importer in `lib/`, `bin/` and `test/` (the four `core/layout/` rules included), imports only.
- `git mv test/dart_source_test.dart test/core/dart_source_test.dart`.

## Don't

- Don't split the file: the gate helpers in it stay with `isGenerated`.
