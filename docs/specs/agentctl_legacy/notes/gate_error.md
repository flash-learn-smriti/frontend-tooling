---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# GateError

The thrown error every gate and command turns into a JSON error and exit 2.

Where it lives: `tool/agentctl/lib/src/result.dart` today, `tool/agentctl/lib/src/core/result.dart`
from 01-03, beside `GateResult`. `InfraFailure` extends it (`core/infra_failure.dart` from 01-02).

## Facts

- `orThrow()` (`core/failure_bridge.dart`) turns a `Failure` into a `GateError` with the same message.
- Its messages are part of the CLI contract (A10, A11).

## Decisions

D5.
