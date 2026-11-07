---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A11
---
# A11 · the CLI unchanged

Given any step that changes `lib/agentctl.dart`, `lib/src/core/cli/` or a command, when its
verify runs, then `test/agentctl_dispatch_test.dart` and `test/agentctl_gate_output_test.dart`
pass unchanged: every command name, flag, JSON output and exit code is today's.

## Decisions

D2, D21.
