---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A20
---
# A20 · A real device run through the gate sandbox

Given a scratch app made with `flutter create --offline` and an `integration_test/smoke_test.dart` with two cases (one passing, one failing on an `expect`), when it is run through `tool/agentctl/sandbox/run.sh` as `agentctl t <file>` with the network off and no host display, then both cases are reported by their names with the right results, the failing one under its `integration_test/` path.

## Decisions

[[specs/agentctl_integration_test/notes/d4_probe_and_smoke|D4]]
