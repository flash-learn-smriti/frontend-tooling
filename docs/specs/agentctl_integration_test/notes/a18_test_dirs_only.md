---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A18
---
# A18 · Workspace gate and coverage keep test/ only

Given a workspace where `apps/smriti` has both `test/` and `integration_test/`, when the workspace gate and its coverage run build their commands, then each `flutter test` command names no `integration_test` path and runs in the package directory with no file list, as today.

## Decisions

[[specs/agentctl_integration_test/notes/d17_out_of_scope|D17]]
