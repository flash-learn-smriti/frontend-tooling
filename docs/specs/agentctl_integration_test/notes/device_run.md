---
tags:
  - spec-note
topic: agentctl_integration_test
kind: rule
---
# Device run

How agentctl runs an integration file, or a verify command that is one. Code: `tool/agentctl/lib/src/gates/domain/device_tests.dart`.

- **Integration file**: `isIntegrationTest(path)` ([[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]]); the path is package-relative here (`integration_test/flows/b_test.dart`).
- `runFlutterTests(ws, packageDir, files)` splits `files`: the others run in one command exactly as today; each integration file runs alone through `Future<TestRun> runDeviceTest(Workspace ws, String packageDir, String file)`:
  1. `final display = ws.devices.display();` `final env = await display.start();` (a [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]] propagates, and no `flutter` runs);
  2. `ws.runWithEnv('flutter', ['test', '--no-pub', '-d', 'linux', '--reporter', 'json', file], cwd: packageDir, env: {...gateTestEnv, ...env}, timeout: ws.devices.fileTimeout)` — no `--timeout`: a `-d linux` run ignores it ([[specs/agentctl_integration_test/notes/probe_findings|P8]]), so each case carries its own ([[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]);
  3. `await display.stop()` in a `finally`.
  Then `TestRun.parse` as for any run (it already skips non-JSON lines, and a failed `expect` on the device arrives as `testDone` `result: "error"`, which it already counts as failing). `TestRun combineRuns(List<TestRun> runs)` joins them: the first non-zero `exitCode` (else 0), all `tests`, all `loadErrors`, the last non-empty `rawTail`.
- **Device command**: `isDeviceCommand(command)` is true for a `flutter test` command whose arguments hold `-d linux` (or `--device-id linux`). Green runs one through `Future<ProcResult> runVerifyCommand(Workspace ws, String command)`: a device command gets the display env and `ws.devices.fileTimeout` around `ws.runWithEnv('bash', ['-c', command], …)`; any other command is `ws.bash(command)` as today.
- **Case timeout**: every `testWidgets` in an `integration_test/` file passes `timeout: const Timeout(Duration(minutes: 5))`; test code holds it, the test-writer prompt asks for it and nothing enforces it ([[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]). Four such cases plus a cold build fit in `device_file_minutes`.
- A gate that catches it fails with `display_unavailable: [<reason>]` in its verdict data, which halts with no fixer ([[specs/agentctl_integration_test/notes/d14_display_halts|D14]]).

## Decisions

[[specs/agentctl_integration_test/notes/d2_display_on_demand|D2]], [[specs/agentctl_integration_test/notes/d7_device_budgets|D7]], [[specs/agentctl_integration_test/notes/d11_green_twice|D11]], [[specs/agentctl_integration_test/notes/d18_name_matching|D18]], [[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]
