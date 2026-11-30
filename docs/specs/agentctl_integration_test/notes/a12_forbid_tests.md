---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A12
---
# A12 · forbid_tests covers integration_test

Given a step with `forbid_tests: ['pumpAndSettle\\(']` whose agents added the line `await tester.pumpAndSettle();` to `apps/smriti/integration_test/flows/launch_test.dart`, when check runs, then it fails with `forbidden` naming that file. Given the same pattern under `forbid:` only, then the line is not reported.

## Decisions

[[specs/agentctl_integration_test/notes/d9_refactor_scan|D9]]
