---
id: 03-08
title: agentctl t runs device files and the gate binary gets a real display
packages: [tool/agentctl]
tdd: strict
decisions: [D5, D7]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/agent_tools.dart
  - tool/agentctl/lib/agentctl.dart
tests:
  - file: tool/agentctl/test/gates/presentation/agent_tools_test.dart
    cases:
      - "t on an integration file with no display fails with device runs happen in the gates and runs no flutter (A14)"
      - "t on an integration file with a display runs it as a device run (A14)"
      - "a failing integration case is listed under its integration_test path (A14, A20)"
passes_at_red: ["t on an integration file with a display runs it as a device run (A14)"]
exemplar: tool/agentctl/test/gates/presentation/agent_tools_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/presentation/agent_tools_test.dart test/agentctl_dispatch_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): agentctl t runs device files on the display"
---
# 03-08 · Agent t

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] ·
[[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]] · [[specs/agentctl_integration_test/notes/device_run|device run]] · [[specs/agentctl_integration_test/notes/device_budgets|device budgets]].

## Goal

`agentctl t` and every gate in the gate binary use `XvfbDisplay`; where no display can start, `t` says so plainly
([[specs/agentctl_integration_test/notes/a14_agent_t|A14]], [[specs/agentctl_integration_test/notes/d5_agent_t|D5]]).

## Do

- `agent_tools.dart` `testFiles`: catch `DisplayUnavailable` and throw
  `GateError('device runs happen in the gates: ${e.reason}')` (exit 2 through `AgentctlRunner`).
- `agent_tools.dart`: failing entries are built with `t.file.indexOf('test/')`, which turns
  `integration_test/flows/x_test.dart` into `test/flows/x_test.dart`; key on the package-relative file instead, so an
  entry reads `<dir>/integration_test/flows/x_test.dart: <case>`.
- `lib/agentctl.dart`: the gate `Workspace` is built before `config` is known; after `config` and before
  `pushRunScope`, rebuild it as `Workspace(ws.root, shell, files: files, gitDir: ws.gitDir, devices: DeviceRuns(display: XvfbDisplay.io, fileTimeout: Duration(minutes: budgets.deviceFileMinutes)))`,
  reading `budgets` from the `ConfigRepository.budgets()` call the file already makes (defaults when it fails).
- Tests build `Workspace` with `devices:` and a fake display like 03-04's; the third answers the device call with a
  failing case and asserts the entry's path.

## Don't

- Don't route `t` through `run.sh` ([[specs/agentctl_integration_test/notes/d5_agent_t|D5]]).
- Don't touch the prompts; 03-09 does.
