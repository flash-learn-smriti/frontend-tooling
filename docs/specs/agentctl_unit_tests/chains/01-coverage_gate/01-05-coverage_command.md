---
id: 01-05
title: "agentctl coverage"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/coverage.dart
  - tool/agentctl/lib/src/gates/presentation/commands/coverage_command.dart
stubs: |
  // lib/src/gates/domain/coverage.dart
  Future<GateResult> measureCoverage(Workspace ws, String packageDir) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/domain/coverage_test.dart
    cases:
      - "measureCoverage runs the package's tests with coverage and reads the lcov they wrote (A9)"
      - "a passing run is ok with summary 'tool/agentctl line coverage 88.7% (8901/10026 lines)' and data percent, hit and executable (A9)"
      - "an lcov left by an earlier run is deleted before the tests run (A9)"
      - "a failing run is not ok and names how many tests failed, with no percentage (A9)"
      - "a passing run that writes no lcov is not ok with summary '<packageDir>: no coverage/lcov.info written' (A9)"
exemplar: tool/agentctl/test/github/data/datasources/gh_command_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/gates/domain/coverage_test.dart test/core/cli/command_table_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): agentctl coverage prints a package's line coverage"
---
# 01-05 · agentctl coverage

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/line_coverage|line coverage]].

## Goal

One function, and a command over it, that measures a package's line coverage, for the human's
recipe (02-02) and for `feature-start` (01-06) (A9).

## Do

- `coverage.dart` (gates domain): `measureCoverage` as the line coverage note says — delete
  `<packageDir>/coverage/lcov.info` through `ws.files`, `runPackageTests(ws, packageDir,
  coverage: true)`, then `lineCoverageOf`. Ok: `GateResult('coverage', ok: true, summary:
  '<packageDir> line coverage <p>% (<hit>/<executable> lines)', data: {'percent': <p as double>,
  'hit':, 'executable':})`. Not ok: summary `'<packageDir>: <n> failing tests'`, or
  `'<packageDir>: tests do not compile'` when the run did not compile, or
  `'<packageDir>: no coverage/lcov.info written'` when it passed without one.
- `coverage_command.dart`: `CoverageCommand extends GateCommand`, `@Injectable(as:
  AgentctlCommand)`, name `coverage`, usage `coverage <package-dir>`, description
  `line coverage of a package's hand-written lib/`, `gate()` →
  `measureCoverage(workspace, arg(0, 'package-dir'))`. Regenerate and commit
  `injection.config.dart` (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Tests over `Workspace('/w', shell, files: MemoryFileStore())` with a RecordingShell whose
  `onCall` for `dart test` writes `/w/tool/agentctl/coverage/lcov.info` (8901 of 10026 lines hit
  under `SF:lib/a.dart`) and answers the JSON reporter output of one passing test (build it as
  `test/flutter_tests_test.dart`'s `_events` does); `/w/tool/agentctl/pubspec.yaml` is
  `name: agentctl` (no Flutter). The failing case answers two failing tests and exit 1.
- Test-writer: in `test/core/cli/command_table_test.dart` add the row `'coverage': _none`, and
  "the container registers exactly the 32 commands of the CLI (A2)" becomes "the container
  registers exactly the 33 commands of the CLI (A2)" with `hasLength(33)`; nothing else changes.

## Don't

- Don't put `measureCoverage` under `gates/presentation/`: `feature-start` may import only
  another area's `domain/` (D23).
- Don't print from `measureCoverage`; the command's result JSON carries the summary.
