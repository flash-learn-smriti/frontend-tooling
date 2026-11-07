---
id: 01-03
title: "GateResult and GateError into core; writeReport into core/cli"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D15]
read: []
files:
  - tool/agentctl/lib/src/core/result.dart
  - tool/agentctl/lib/src/result.dart
  - tool/agentctl/lib/src/core/cli/report_file.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/result_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): GateResult into core, writeReport into core/cli"
---
# 01-03 · GateResult and GateError into core; writeReport into core/cli

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/file_store|FileStore]] · [[specs/agentctl_legacy/notes/gate_error|GateError]].

## Goal

`GateResult` and `GateError` live in `core/result.dart`, and `writeReport` — the only part that needs a `FileStore` — in `core/cli/report_file.dart`, its only caller's folder (D5).

## Do

- `git mv lib/src/result.dart lib/src/core/result.dart`; move `writeReport` (body unchanged) into the new `lib/src/core/cli/report_file.dart`, and make its `files` parameter `required` (its one caller already passes it).
- Repoint every importer in `lib/`, `bin/` and `test/` (about 90 lib files), imports only; `lib/src/core/cli/agentctl_command.dart` imports both new files.
- `git mv test/result_test.dart test/core/result_test.dart`; its `writeReport` cases import `report_file.dart`.
- `git mv lib/src/result.freezed.dart lib/src/core/result.freezed.dart`, then regenerate, per the move rules.

## Don't

- Don't change `toJson`'s keys or their order.
- Don't leave `lib/src/result.dart` behind as a re-export.
