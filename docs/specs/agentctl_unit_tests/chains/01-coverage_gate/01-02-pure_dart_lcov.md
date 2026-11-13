---
id: 01-02
title: "Pure-Dart packages write lcov"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D20]
read: []
files:
  - tool/agentctl/lib/src/flutter_tests.dart
tests:
  - file: tool/agentctl/test/flutter_tests_test.dart
    cases:
      - "runPackageTests with coverage runs dart test --coverage-path=coverage/lcov.info in a package without the Flutter SDK (A3)"
      - "runPackageTests without coverage passes no coverage flag to dart test (A3)"
      - "(guard) runPackageTests with coverage still runs flutter test --coverage in a Flutter package (A3)"
passes_at_red:
  - "runPackageTests without coverage passes no coverage flag to dart test (A3)"
  - "(guard) runPackageTests with coverage still runs flutter test --coverage in a Flutter package (A3)"
exemplar: tool/agentctl/test/github/data/datasources/gh_command_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/flutter_tests_test.dart test/workspace_gate_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): pure-Dart packages report coverage too"
---
# 01-02 · lcov for pure-Dart packages

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/line_coverage|line coverage]].

## Goal

A package without the Flutter SDK writes `coverage/lcov.info` when its tests run with coverage,
so the chain gate's diff coverage and the agentctl floor can read it (A3).

## Do

- `flutter_tests.dart` `_packageTest`: with `coverage` in a package that is not Flutter, add
  `--coverage-path=coverage/lcov.info` (after `json`, before the files); a Flutter package keeps
  `--coverage`. Delete the `ponytail:` comment above it, which this resolves.
- `test/flutter_tests_test.dart`, group `the test runner`: the case "runPackageTests asks dart
  test for no coverage" pins the old behaviour, so the test-writer replaces it by the first case
  (same `_packageWorkspace(_dartPubspec)` setup; args exactly `['test', '--reporter', 'json',
  '--coverage-path=coverage/lcov.info']`). The other two cases sit beside it; the guard uses
  `_flutterPubspec` and expects `['test', '--no-pub', '--reporter', 'json', '--coverage']`.

## Don't

- Don't change `runFlutterTests` (no coverage there) or `workspaceGate`; 01-04 does.
- Don't add the `coverage` package: `--coverage-path` is part of `package:test`.
