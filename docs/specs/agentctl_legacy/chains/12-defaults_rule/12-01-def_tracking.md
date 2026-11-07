---
id: 12-01
title: "chainFields requires its clock; gh-sync passes one"
packages: [tool/agentctl]
tdd: refactor
version: 0.90.12
decisions: [D14, D23]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/tracking.dart
  - tool/agentctl/lib/src/feature/presentation/publish_plan.dart
  - tool/agentctl/lib/src/feature/presentation/commands/gh_sync_command.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/tracking_test.dart test/publish_plan_test.dart test/orchestrator/clock_sites_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): tracking takes its clock"
---
# 12-01 · chainFields requires its clock; gh-sync passes one

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/adapter_defaults|adapter defaults]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

No default adapter is left in `tracking.dart` (requirement 4).

## Do

- `tracking.dart`: `chainFields(..., {required Clock clock})`; `ghSync` takes `required Clock clock` and passes it; drop the `system_clock.dart` import.
- `publish_plan.dart`: `chainFields(..., clock: clock)`; `gh_sync_command.dart`: `clock: GetIt.instance<Clock>()`.
- `test/tracking_test.dart`: its `ghSync` call passes `clock:`.

## Don't

- Don't change a board field's value.
