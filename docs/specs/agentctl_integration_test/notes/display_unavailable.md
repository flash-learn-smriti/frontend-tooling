---
tags:
  - spec-note
topic: agentctl_integration_test
kind: entity
---
# DisplayUnavailable

The exception a [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] throws when it cannot start (`tool/agentctl/lib/src/workspace/domain/virtual_display.dart`): `DisplayUnavailable(this.reason)`, `toString()` → `display unavailable: <reason>`. `runFlutterTests` and `runVerifyCommand` let it propagate; red and green turn it into `display_unavailable: [<reason>]` in their verdict data, which halts with no fixer; `agentctl t` turns it into `GateError('device runs happen in the gates: <reason>')`.

## Decisions

[[specs/agentctl_integration_test/notes/d14_display_halts|D14]], [[specs/agentctl_integration_test/notes/d5_agent_t|D5]]
