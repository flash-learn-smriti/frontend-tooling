---
id: 14-04
title: "spec into plan/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/spec.dart
  - tool/agentctl/lib/src/spec.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan/domain/spec_frontmatter_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')spec\.dart''']
commit: "refactor(agentctl): spec into plan/domain"
---
# 14-04 · spec into plan/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/spec.dart` moves to `lib/src/plan/domain/spec.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/spec.dart lib/src/plan/domain/spec.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/spec_frontmatter_test.dart test/plan/domain/spec_frontmatter_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
