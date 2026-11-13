---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: decision
id: D16
---
# D16 · No fixtures

Unit steps carry `forbid_tests` against `chainFixture(`, `chainRun(`, `Fixture.create(`, `IoShell(`, `Directory.systemTemp` and `Process.` (except the smoke steps). *(planner)*
