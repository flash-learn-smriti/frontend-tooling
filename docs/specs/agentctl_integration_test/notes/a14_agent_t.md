---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A14
---
# A14 · agentctl t fails clearly with no display

Given `agentctl t apps/smriti/integration_test/flows/launch_test.dart` where the display throws `DisplayUnavailable`, when it runs, then it exits non-zero, prints `device runs happen in the gates: <reason>`, and runs no `flutter` command. Given a display that starts (as in the gate sandbox), then the file runs as [[specs/agentctl_integration_test/notes/a5_device_run|A5]] says.

## Decisions

[[specs/agentctl_integration_test/notes/d5_agent_t|D5]]
