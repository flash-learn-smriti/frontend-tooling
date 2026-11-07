---
id: 19-02
title: "estimates into reporting/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/reporting/domain/estimates.dart
  - tool/agentctl/lib/src/estimates.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/reporting/domain/estimates_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')estimates\.dart''']
commit: "refactor(agentctl): estimates into reporting/domain"
---
# 19-02 · estimates into reporting/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/estimates.dart` moves to `lib/src/reporting/domain/estimates.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/estimates.dart lib/src/reporting/domain/estimates.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/estimates_test.dart test/reporting/domain/estimates_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
