---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A5
---
# A5 · Integration files run on a virtual display, unit files as before

Given a package with `test/a_test.dart` and `integration_test/flows/b_test.dart`, when `runFlutterTests` runs both, then:

- `test/a_test.dart` runs as today: `flutter test --no-pub --reporter json --timeout 60s test/a_test.dart`, env `CI=false`, no `DISPLAY`;
- `integration_test/flows/b_test.dart` runs in its own command, `flutter test --no-pub -d linux --reporter json integration_test/flows/b_test.dart` (no `--timeout`), env `CI=false`, `DISPLAY=:99`, `GDK_BACKEND=x11`, `NO_AT_BRIDGE=1`, with a shell timeout of `device_file_minutes`;
- the display was started once before the device command and stopped after it, also when the command timed out (exit 124);
- the returned run holds the cases of both files.

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]], [[specs/agentctl_integration_test/notes/d7_device_budgets|D7]], [[specs/agentctl_integration_test/notes/d13_device_env|D13]], [[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]
