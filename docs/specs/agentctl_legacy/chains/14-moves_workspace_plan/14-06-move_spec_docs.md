---
id: 14-06
title: "spec_docs into plan/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D11, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/spec_docs.dart
  - tool/agentctl/lib/src/commands/spec_docs.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan/domain/spec_docs_test.dart test/import_order_test.dart"
forbid: ['\bprint\(', '(/src/|\.\./|'')commands/spec_docs\.dart''']
commit: "refactor(agentctl): spec_docs into plan/domain"
---
# 14-06 · spec_docs into plan/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`lib/src/commands/spec_docs.dart` moves to `lib/src/plan/domain/spec_docs.dart`, its place in the placement map (requirement 1).

## Do

- `git mv lib/src/commands/spec_docs.dart lib/src/plan/domain/spec_docs.dart`, body unchanged ([[specs/agentctl_legacy/notes/move_rules|move rules]]).
- Repoint every importer in `lib/`, `bin/` and `test/`, imports only.
- Move its tests: `git mv test/spec_docs_test.dart test/plan/domain/spec_docs_test.dart`.

## Don't

- Don't leave a re-export or a copy at the old path.
- Don't change a body, a case name or an assertion.
