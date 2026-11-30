---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A1
---
# A1 · An integration test file is accepted

Given a step on `smriti` with `tests: [{file: apps/smriti/integration_test/flows/launch_test.dart, cases: [four names]}]`, when plan-check runs, then it reports no issue about the test file.

## Decisions

[[specs/agentctl_integration_test/notes/d6_linux_packages|D6]]
