---
id: 15-03
title: "diff_coverage into gates/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/diff_coverage.dart
  - tool/agentctl/lib/src/diff_coverage.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/gates/domain/diff_coverage_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')diff_coverage\.dart''']
commit: "refactor(agentctl): diff_coverage into gates/domain"
---
# 15-03 · diff_coverage into gates/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/diff_coverage.dart` moves to `lib/src/gates/domain/diff_coverage.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/diff_coverage.dart lib/src/gates/domain/diff_coverage.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/diff_coverage_test.dart test/gates/domain/diff_coverage_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
