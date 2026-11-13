---
id: 01-21
title: "dart test for non-Flutter packages"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D12, D13]
read: ["tool/agentctl/lib/src/flutter_tests.dart"]
files:
  - tool/agentctl/lib/src/flutter_tests.dart
stubs: |
  // tool/agentctl/lib/src/flutter_tests.dart
  bool usesFlutter(Workspace ws, String dir);
tests:
  - file: tool/agentctl/test/flutter_tests_test.dart
    cases:
      - "runFlutterTests runs dart test --reporter json in a package without the Flutter SDK (A18)"
      - "(guard) runFlutterTests runs flutter test --no-pub in a Flutter package (A28)"
      - "a dart test resolution failure is reported as an infra failure, not failing cases"
      - "runPackageTests asks dart test for no coverage"
passes_at_red: ["(guard) runFlutterTests runs flutter test --no-pub in a Flutter package (A28)"]
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/flutter_tests_test.dart"]
forbid: []
commit: "feat(agentctl): gates test non-Flutter packages with dart test"
---
# 01-21 · dart test for non-Flutter packages

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Goal

Every gate can test `tool/agentctl`: the [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]].

## Do

- `usesFlutter(ws, dir)`: the package pubspec has a dependency with `sdk: flutter`.
- `_flutterTest` → `_packageTest`: `dart test --reporter json [--timeout …] <files>` when not Flutter (no `--no-pub`: it has none); keep `gateTestEnv`.
- A run with no JSON test events and pub's resolution error on stderr → the same infra classification `flutter test` failures get.
- Coverage: no `--coverage` for a non-Flutter package — `ponytail:` comment: a pure-Dart package under `packages/` would lose diff coverage until `agentctl_test_pyramid`.

## Don't

- Don't special-case the path `tool/agentctl` (D12).
