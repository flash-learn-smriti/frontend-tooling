---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A13
---
# A13 · A refactor cannot lose an integration case

Given a `refactor` step that removes the case `desktop: a fresh install lands on Welcome (A1)` from `apps/smriti/integration_test/flows/launch_test.dart`, when check runs, then it halts with `lost_cases` naming it. The refactor verdict still runs only `test/` files for `failing_cases`.

## Decisions

[[specs/agentctl_integration_test/notes/d9_refactor_scan|D9]]
