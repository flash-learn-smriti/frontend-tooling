---
id: 02-03
title: "shell.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D16]
read: []
files:
  - tool/agentctl/lib/src/shell.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/flutter_tests_test.dart test/supervision_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): delete the shell barrel"
---
# 02-03 · shell.dart deleted

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No importer reaches the shell port and `IoShell` through `lib/src/shell.dart`, so the boundary check judges the real import.

## Do

- Delete `lib/src/shell.dart` (the shell port and `IoShell`).
- Every importer in `lib/`, `bin/` and `test/` imports the files it actually uses instead, imports only; an area `domain/` or `presentation/` file never imports another area's `data/`.
- Importers import `workspace/domain/shell.dart`; only those that build an `IoShell` (`lib/agentctl.dart`, `orchestrator/entry.dart`, `data/` files, tests) also import `workspace/data/io_shell.dart`.
- Regenerate: the container imports the barrel today ([[specs/agentctl_legacy/notes/move_rules|move rules]]).

## Don't

- Don't replace it with another barrel or an `export` in an importer.
