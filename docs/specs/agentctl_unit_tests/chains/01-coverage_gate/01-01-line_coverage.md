---
id: 01-01
title: "LineCoverage from an lcov report"
packages: [tool/agentctl]
tdd: strict
version: 0.81.0
decisions: [D7, D11]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/entities/line_coverage.dart
stubs: |
  // lib/src/gates/domain/entities/line_coverage.dart
  part 'line_coverage.freezed.dart';

  @freezed
  abstract class LineCoverage with _$LineCoverage {
    const LineCoverage._();
    const factory LineCoverage({required int hit, required int executable}) =
        _LineCoverage;
    double get percent => throw UnimplementedError('tdd-stub');
    bool meets(double floor, {double slack = 0.5}) =>
        throw UnimplementedError('tdd-stub');
  }

  LineCoverage lineCoverageOf(String lcov, String packageDir) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/domain/entities/line_coverage_test.dart
    cases:
      - "counts the hit and executable lines of the package's hand-written lib/ files (A1)"
      - "leaves out generated files and files outside the package's lib/ (A1)"
      - "counts absolute and package-relative SF paths alike (A1)"
      - "percent is rounded down to one decimal: 8901 of 10026 is 88.7 (A2)"
      - "a package with no executable line is 100.0 (A2)"
      - "meets is true at the floor minus 0.5 and false a tenth below it (A5)"
exemplar: tool/agentctl/test/gates/domain/entities/forbid_rule_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/gates/domain/entities/line_coverage_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): line coverage of a package from its lcov report"
---
# 01-01 · LineCoverage

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/line_coverage|line coverage]] ·
[[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]].

## Goal

A pure value for the share of a package's hand-written `lib/` lines a test run hit, with the
rounding and the slack the floor uses (A1, A2, A5).

## Do

- `line_coverage.dart`: the freezed class and `lineCoverageOf` of the stubs, exactly as the line
  coverage note says: `parseLcov` (`lib/src/diff_coverage.dart`) reads the report, `isGenerated`
  (`lib/src/dart_source.dart`) skips generated files, and a path counts when, after `\` → `/`,
  it starts with `lib/` or contains `/<packageDir>/lib/`.
- `percent` and `meets` work in tenths of a percent on integers (`hit * 1000 ~/ executable`), so
  8901/10026 is 88.7 and 882/1000 meets a floor of 88.7.
- Regenerate and commit the freezed part (`dart run tool/agentctl/bin/gen.dart tool/agentctl`
  from the repo root); the test-writer runs it at red too.
- Tests build lcov strings by hand: `SF:/home/u/w/tool/agentctl/lib/a.dart` with `DA:1,1` …,
  `SF:lib/b.dart`, `SF:/home/u/w/tool/agentctl/lib/src/x.g.dart`,
  `SF:/home/u/w/tool/agentctl/test/t.dart`, `SF:/home/u/w/packages/other/lib/c.dart`; the
  package dir is `tool/agentctl`. The meets case: `LineCoverage(hit: 882, executable: 1000)`
  meets 88.7, `LineCoverage(hit: 881, executable: 1000)` does not.

## Don't

- Don't compare doubles: 88.7 − 0.5 is not exactly 88.2 in binary.
- Don't touch `diff_coverage.dart`'s diff-coverage check or its 90 % threshold.
