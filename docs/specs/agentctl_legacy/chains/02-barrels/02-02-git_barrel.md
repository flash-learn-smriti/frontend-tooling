---
id: 02-02
title: "git.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/git.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/step_context_test.dart test/gate_cache_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): delete the git barrel"
---
# 02-02 · git.dart deleted

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No importer reaches `Change` and `isGateIgnored` through `lib/src/git.dart`, so the boundary check judges the real import.

## Do

- Delete `lib/src/git.dart` (`Change` and `isGateIgnored`).
- Every importer in `lib/`, `bin/` and `test/` imports the files it actually uses instead, imports only; an area `domain/` or `presentation/` file never imports another area's `data/`.
- Importers import `workspace/domain/entities/git_entities.dart`.

## Don't

- Don't replace it with another barrel or an `export` in an importer.
