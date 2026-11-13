---
id: 09-06
title: "InfraRetry's clock required"
packages: [tool/agentctl]
tdd: refactor
decisions: [D5, D14]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/retry.dart
  - tool/agentctl/lib/src/core/di/run_scope.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/retry_test.dart test/orchestrator/retry_either_test.dart test/core/di/run_scope_test.dart test/repo_retry_test.dart test/import_order_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): InfraRetry takes its clock"
---
# 09-06 · InfraRetry's clock required

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/infra_retry|InfraRetry]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

`InfraRetry` takes its clock from the caller (requirement 4).

## Do

- `retry.dart`: `required this.clock`; drop the `system_clock.dart` import.
- `run_scope.dart`: `lenientRetry` takes `required Clock clock` (importing `workspace/domain/clock.dart`, D5) and passes it.
- `lib/agentctl.dart`: every `InfraRetry(...)` (the strict one, the `GitFor` and the discovery one) passes `clock`, and `lenientRetry` gets `clock: clock`.
- Tests: every remaining `InfraRetry(` without `clock` (about 16) and `lenientRetry` (2) pass the test's clock.

## Don't

- Don't change the retry budget or delays.
