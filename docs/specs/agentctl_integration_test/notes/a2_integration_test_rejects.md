---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A2
---
# A2 · Integration files outside a Linux runner or misnamed are rejected

Given the same file listed on a step on `design` (no `linux/` directory), when plan-check runs, then it reports `test file packages/design/integration_test/flows/launch_test.dart needs a package with a linux/ runner`. Given `apps/smriti/integration_test/flows/launch.dart` on `smriti`, then it reports `test file apps/smriti/integration_test/flows/launch.dart is not *_test.dart`.

## Decisions

[[specs/agentctl_integration_test/notes/d6_linux_packages|D6]]
