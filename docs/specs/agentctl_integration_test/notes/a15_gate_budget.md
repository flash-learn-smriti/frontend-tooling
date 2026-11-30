---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A15
---
# A15 · Step gates of a device step get the device budget

Given `config.yaml` `budgets:` with `step_gate_minutes: 40`, `device_gate_minutes: 75` and `device_file_minutes: 30`, when a step gate runs for a step with a test file under `integration_test/`, then its timeout is 75 minutes; for any other step it stays 40, and the workspace gate keeps `workspace_gate_minutes`. A `budgets:` block without the two new keys reads `device_gate_minutes` 75 and `device_file_minutes` 30.

## Decisions

[[specs/agentctl_integration_test/notes/d7_device_budgets|D7]]
