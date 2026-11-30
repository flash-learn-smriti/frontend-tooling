---
tags:
  - spec-note
topic: agentctl_integration_test
kind: decision
id: D19
---
# D19 · Each device case carries its own timeout

`flutter test -d linux` ignores `--timeout` ([[specs/agentctl_integration_test/notes/probe_findings|P8]]: a 40 s case passed under `--timeout 15s`), while a per-test `timeout:` is honoured and lets the next case run. So the [[specs/agentctl_integration_test/notes/device_run|device run]] passes no `--timeout` (there is no `deviceCaseTimeout`), every `testWidgets` in an `integration_test/` file passes `timeout: const Timeout(Duration(minutes: 5))`, the test-writer prompt (03-09) and the guides (06-01) say so, and nothing in agentctl enforces it; `device_file_minutes` is the backstop. (user)

## Decisions

[[specs/agentctl_integration_test/notes/d7_device_budgets|D7]]
