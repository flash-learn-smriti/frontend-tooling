---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A3
---
# A3 · An integration file holds at most four cases

Given an agent step whose one test file is under `integration_test/`, when it lists 5 cases, then plan-check reports `5 cases in apps/smriti/integration_test/flows/launch_test.dart: an integration_test file takes at most 4`; with 4 cases it reports no size issue. A `test/` file still takes 6, and a `characterize` step's 6-case total still applies.

## Decisions

[[specs/agentctl_integration_test/notes/d3_four_cases|D3]]
