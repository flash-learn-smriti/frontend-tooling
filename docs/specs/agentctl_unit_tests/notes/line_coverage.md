---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: entity
---
# line coverage

The share of a package's hand-written `lib/` lines that its own test run executed. The gate
uses it for `tool/agentctl`, the [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]] holds it up,
and `agentctl coverage` prints it.

Where it lives: `LineCoverage` and `lineCoverageOf` in
`tool/agentctl/lib/src/gates/domain/entities/line_coverage.dart` (01-01);
`measureCoverage` in `tool/agentctl/lib/src/gates/domain/coverage.dart` (01-05).

## Facts

- `LineCoverage` is freezed: `hit` and `executable` (ints). `percent` is a `double`, the exact
  ratio × 100 rounded **down** to one decimal (`(hit * 1000 ~/ executable) / 10`); 100.0 when
  `executable` is 0. `meets(double floor, {double slack = 0.5})` is `percent >= floor - slack`
  compared in tenths (`hit * 1000 ~/ executable >= ((floor - slack) * 10).round()`) so 88.2 meets
  88.7 exactly.
- `lineCoverageOf(String lcov, String packageDir)` reads the report with `parseLcov`
  (`lib/src/diff_coverage.dart`) and counts a `DA:` line of a file whose `SF:` path, with `\`
  turned into `/`, either starts with `lib/` or contains `/<packageDir>/lib/`; it skips
  `isGenerated` files (`lib/src/dart_source.dart`). A line counts as hit when its count is > 0.
- `toString`-free: the texts are built where they are shown — `88.7% (8901/10026 lines)`.
- The lcov comes from `dart test --reporter json --coverage-path=coverage/lcov.info` run in the
  package (A3); `--coverage-path` is built into `package:test`, so no `coverage` dependency.
- `measureCoverage(Workspace ws, String packageDir)` deletes `<packageDir>/coverage/lcov.info`,
  runs `runPackageTests(ws, packageDir, coverage: true)` (`lib/src/flutter_tests.dart`), and
  returns a `GateResult` named `coverage`: ok with summary
  `<packageDir> line coverage <percent>% (<hit>/<executable> lines)` and data
  `{percent, hit, executable}`; not ok with summary `<packageDir>: <n> failing tests` (or
  `<packageDir>: tests do not compile`) when the run is red.

## Decisions

D11, D23.
