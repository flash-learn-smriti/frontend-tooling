---
tags:
  - spec-note
topic: agentctl_integration_test
kind: rule
---
# Device budgets

Two `budgets:` keys in `tool/agentctl/config.yaml`, read into `Budgets` (`tool/agentctl/lib/src/chain/domain/entities/budgets.dart`):

- `device_file_minutes: 30` → `Budgets.deviceFileMinutes` (default 30): the shell timeout of one [[specs/agentctl_integration_test/notes/device_run|device run]] (a planned integration file, or a `-d linux` verify command). Four cases at their 5-minute cap plus a cold `flutter build linux --debug` (46 s on the probe machine, [[specs/agentctl_integration_test/notes/probe_findings|P7]]) fit in it.
- `device_gate_minutes: 75` → `Budgets.deviceGateMinutes` (default 75; green may run a device file twice, [[specs/agentctl_integration_test/notes/d11_green_twice|D11]]): the gate watchdog for every step gate (`red`, `green`, `polish`, `check`, `quick`, `snap`) of a step that has a test file under `integration_test/`. Other steps keep `step_gate_minutes`; `chain-gate` and `bench` keep `workspace_gate_minutes`.
- `Budgets.gateTimeout(String name, {bool device = false})`: `device` and a step gate → `deviceGateMinutes`.
- The per-case cap is the test's own `timeout: const Timeout(Duration(minutes: 5))`, not a budget and not a flag ([[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]).

Raised budgets take effect only after the change is merged into `dev` (trusted root).

## Decisions

[[specs/agentctl_integration_test/notes/d7_device_budgets|D7]], [[specs/agentctl_integration_test/notes/d3_four_cases|D3]], [[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]
