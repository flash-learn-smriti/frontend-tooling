---
id: 03-04
title: runFlutterTests runs integration files as device runs
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D7, D13, D18, D19]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/device_tests.dart
  - tool/agentctl/lib/src/gates/domain/flutter_tests.dart
  - tool/agentctl/lib/src/workspace/domain/workspace.dart
stubs: |
  // lib/src/gates/domain/device_tests.dart
  Future<TestRun> runDeviceTest(Workspace ws, String packageDir, String file) => throw UnimplementedError('tdd-stub');
  TestRun combineRuns(List<TestRun> runs) => throw UnimplementedError('tdd-stub');
  // lib/src/workspace/domain/workspace.dart (not a tdd-stub: a new named constructor parameter)
  Workspace(this.root, this.shell, {this.gitDir, required this.files, this.devices = DeviceRuns.none});
  final DeviceRuns devices;
tests:
  - file: tool/agentctl/test/gates/domain/device_tests_test.dart
    cases:
      - "a test/ file runs as before, with no display started (A5)"
      - "an integration file runs alone with -d linux and no --timeout, the display env and the file timeout (A5)"
      - "the display is stopped after the device run, also when it timed out (A5)"
      - "combineRuns keeps every case in order and the first non-zero exit code (property)"
      - "a failing device case keeps its planned name among build lines that are not JSON (A7)"
      - "a DisplayUnavailable propagates and no flutter command runs (A6)"
passes_at_red: ["a test/ file runs as before, with no display started (A5)"]
exemplar: tool/agentctl/test/gates/domain/solve_conflict_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/gates/domain/device_tests_test.dart test/gates/domain/flutter_tests_test.dart"
forbid: ['\bprint\(', '--plain-name', 'deviceCaseTimeout']
commit: "feat(agentctl): integration files run on a virtual display"
---
# 03-04 · Device tests

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/device_run|device run]] · [[specs/agentctl_integration_test/notes/recording_shell|RecordingShell]] · [[specs/agentctl_integration_test/notes/display_unavailable|DisplayUnavailable]]
[[specs/agentctl_integration_test/notes/virtual_display|virtual display]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

Every caller of `runFlutterTests` (red, green, check, `t`) runs an integration file as a device run
([[specs/agentctl_integration_test/notes/a5_device_run|A5]], [[specs/agentctl_integration_test/notes/a7_device_parse|A7]]).

## Do

- `workspace.dart`: the `devices` field of the stubs; every existing `Workspace(` call keeps compiling unchanged.
- `device_tests.dart`: `runDeviceTest` and `combineRuns` exactly as the device run note says.
- `flutter_tests.dart` `runFlutterTests`: when `files` holds integration files (`isIntegrationTest`), run the others
  through `_packageTest` as today (skipped when none are left) and each integration file through `runDeviceTest`, in
  the given order, and return `combineRuns` of them. With no integration file, nothing changes.
- Tests: `Workspace('/w', shell, files: MemoryFileStore(), devices: DeviceRuns(display: () => fake, fileTimeout: Duration(minutes: 30)))`
  with a `RecordingShell` (assert `calls`, `envs`, `timeouts`) and a hand-written fake `VirtualDisplay` recording
  `start`/`stop` and returning `{'DISPLAY': ':99', 'GDK_BACKEND': 'x11', 'NO_AT_BRIDGE': '1'}`. Answer the device call
  with json lines from [[specs/agentctl_integration_test/notes/a7_device_parse|A7]] (the failed case's `testDone` has `"result": "error"`, `"isFailure": false`) through an `onCall` matcher that keys on `-d linux` (so the case fails
  until the device command exists) (`testStart`/`error`/`testDone` events plus
  `Building Linux application...`); the timeout case answers `ProcResult(124, '', '')`. The `combineRuns` case is
  a plain `test` looping over 200 inputs from `Random(7)` (`dart:math`; agentctl has no `fuzzProperty`, its AGENTS.md rule 3) over generated lists of `TestRun`s (exit codes 0/1, random case names).

## Don't

- Don't change `runPackageTests`, the workspace gate or coverage ([[specs/agentctl_integration_test/notes/d17_out_of_scope|D17]]).
- Don't catch `DisplayUnavailable` here; the gates do (03-05, 03-06, 03-08).
- Don't pass `--timeout` to the device command; `-d linux` ignores it ([[specs/agentctl_integration_test/notes/d19_case_timeout|D19]]).
- Don't add `--plain-name` ([[specs/agentctl_integration_test/notes/d18_name_matching|D18]]).
