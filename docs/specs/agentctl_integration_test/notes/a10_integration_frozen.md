---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A10
---
# A10 · Files under integration_test are frozen after red

Given a step whose red commit added `apps/smriti/integration_test/harness/actions.dart`: when an implementer edit to it is left at green, then green reports it as a test change; when the edit drops an `expect` (or a case), then check's snapshot comparison also names the file (`test_drift`). Given a later step's red commit changes the same file, then that later step reports neither.

## Decisions

[[specs/agentctl_integration_test/notes/d9_refactor_scan|D9]]
