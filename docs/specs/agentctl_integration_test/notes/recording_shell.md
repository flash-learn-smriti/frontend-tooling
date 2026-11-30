---
tags:
  - spec-note
topic: agentctl_integration_test
kind: component
---
# RecordingShell

The fake `Shell` agentctl tests use: `tool/agentctl/test/support/recording_shell.dart`, `RecordingShell({passThrough})`. It records every call in `calls` (`(exe, args)`), `envs`, `cwds` and `timeouts`; `onCall(matcher, reply)` answers matching calls with a `ProcResult`. A device-run test asserts on `calls`, `envs` and `timeouts` and answers the `flutter test -d linux` call with json-reporter lines.
