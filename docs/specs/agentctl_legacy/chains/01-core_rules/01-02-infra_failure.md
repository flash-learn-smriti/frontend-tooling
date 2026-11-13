---
id: 01-02
title: "InfraFailure into core"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D18]
read: []
files:
  - tool/agentctl/lib/src/core/infra_failure.dart
  - tool/agentctl/lib/src/orchestrator/retry.dart
  - tool/agentctl/lib/src/core/failure_bridge.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/retry_test.dart test/orchestrator/retry_either_test.dart test/core/failure_bridge_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): InfraFailure into core"
---
# 01-02 · InfraFailure into core

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/gate_error|GateError]].

## Goal

`InfraFailure` lives in `core/infra_failure.dart`, so `failure_bridge.dart` no longer imports `orchestrator/retry.dart` (D18).

## Do

- Cut `class InfraFailure` from `lib/src/orchestrator/retry.dart` into the new `lib/src/core/infra_failure.dart`, body and doc comment unchanged; it imports `result.dart` for `GateError`.
- `retry.dart` and `lib/src/core/failure_bridge.dart` import the new file; `failure_bridge.dart` drops its `orchestrator/retry.dart` import.
- Repoint every other importer that uses `InfraFailure` (lib and test), imports only.

## Don't

- Don't move anything else out of `retry.dart` (the rest moves in its own step).
- Don't add an export of the new file to `retry.dart`.
