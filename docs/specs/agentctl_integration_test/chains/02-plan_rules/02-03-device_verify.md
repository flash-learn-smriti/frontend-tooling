---
id: 02-03
title: plan-check accepts a -d linux verify of integration files
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D10]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/test_paths.dart
  - tool/agentctl/lib/src/plan/domain/step_size_rules.dart
stubs: |
  // lib/src/workspace/domain/test_paths.dart
  bool isDeviceCommand(String command) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/step_size_rules_test.dart
    cases:
      - "accepts a -d linux verify of one integration_test file (A4)"
      - "rejects a verify on a device other than linux (A4)"
      - "rejects a verify of an integration_test file without -d linux (A4)"
      - "rejects a -d linux verify of a test/ file (A4)"
      - "a verify with -x golden is not read as a whole-package run (A4)"
      - "isDeviceCommand holds only for flutter test with -d linux or --device-id linux (property)"
exemplar: tool/agentctl/test/plan/domain/note_id_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/step_size_rules_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check accepts device verify commands"
---
# 02-03 · Device verify

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]] ·
[[specs/agentctl_integration_test/notes/device_run|device run]].

## Goal

The verify form `cd apps/smriti && flutter test --no-pub -d linux integration_test/<path>_test.dart` passes plan-check
and its wrong forms don't ([[specs/agentctl_integration_test/notes/a4_device_verify|A4]], [[specs/agentctl_integration_test/notes/d10_value_options|D10]]).

## Do

- `step_size_rules.dart`: add `-d`, `--device-id`, `-x` and `--exclude-tags` to `_valueOptions`.
- For each `flutter test` verify command (the args `_flutterTest` captures): a device other than `linux` adds
  `verify "<command>" runs on device <device>: only -d linux is supported`; with `-d linux`, each named `.dart` file that
  is not an integration file adds `verify "<command>" runs <file> on a device: -d linux takes integration_test files only`;
  without `-d`, each named integration file adds `verify "<command>" runs an integration_test file without -d linux`.
- `test_paths.dart`: `isDeviceCommand` as the device run note says (`flutter test --no-pub -d linux x` true;
  `flutter test --device-id linux x` true; `flutter test -d chrome x`, `dart test -d linux x`, `dart analyze` false).
- Add the cases to the file 02-02 created, calling `sizeIssues` on `Step.parse` steps as it does; commands and messages
  exactly as in [[specs/agentctl_integration_test/notes/a4_device_verify|A4]]. The `isDeviceCommand` case is a plain `test` looping over 200 inputs from `Random(7)` (`dart:math`; agentctl has no `fuzzProperty`, its AGENTS.md rule 3) over generated argument
  lists (with and without `-d linux`, other devices, `dart test`) plus the literal examples above.

## Don't

- Don't require a device step to carry a verify command, or one command per file.
- Don't touch `runsGoldens`.
