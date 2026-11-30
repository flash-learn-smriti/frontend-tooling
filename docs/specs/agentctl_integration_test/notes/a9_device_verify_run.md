---
tags:
  - spec-note
topic: agentctl_integration_test
kind: behaviour
id: A9
---
# A9 · Green runs a device verify command on the display

Given a `strict` step with `verify: ["cd apps/smriti && flutter test --no-pub -d linux integration_test/flows/launch_test.dart"]`, when green runs its verify commands, then that command runs with the display's env and a `device_file_minutes` shell timeout, and the display is stopped afterwards. A verify command without `-d linux` (`cd apps/smriti && dart analyze`) runs exactly as today, with no display started.

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]], [[specs/agentctl_integration_test/notes/d7_device_budgets|D7]], [[specs/agentctl_integration_test/notes/d11_green_twice|D11]]
