---
id: 02-02
title: "The quick gate"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D18, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/quick_gate.dart
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/quick_gate_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'const IoFileStore\(']
commit: "refactor(agentctl): the quick gate into gates/presentation"
---
# 02-02 · The quick gate

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/refactor_verify|refactor verify]].

## Goal

`quick` and its helpers live in `gates/presentation/quick_gate.dart`, with no `data/` import (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version (02-01 bumped it).
- `lib/src/gates/presentation/quick_gate.dart`: `quick`, `readAllowRemoved`, `_name`, `_analyzeAndTest`, `_changedTests`, `_declarations`, `_gainedTest`, moved unchanged except that `readAllowRemoved`'s `FileStore files = const IoFileStore()` becomes `required FileStore files` (D18). It imports `test_snapshots.dart` (02-01) for `snapshotAt` and `snapshotNow`.
- `lib/src/commands/orchestrator_gates.dart`: delete the moved declarations and the `io_file_store.dart` import if nothing else uses it.
- `lib/agentctl.dart`, the `quick` case: `readAllowRemoved(allow, files: ws.files)`; import `quick_gate.dart` for `quick` and `readAllowRemoved`.
- Tests calling `readAllowRemoved(path)` pass `files: IoFileStore()`, which is what the default gave; repoint their imports.

## Don't

- Don't change `quick`'s signature or result keys (`packages`, `test_drift`, the details entries).
- Don't move `check` or the chain gate here.
