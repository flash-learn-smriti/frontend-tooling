---
id: 02-02
title: "plan.md's Versions table agrees with the steps"
packages: [tool/agentctl]
tdd: strict
decisions: [D22, D26]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/versions_table.dart
stubs: |
  // lib/src/plan/domain/versions_table.dart
  /// A row of plan.md's `## Versions` table.
  typedef VersionRow = ({String package, String from, String to, String step});
  /// The rows under `## Versions` in [planMd]; null without that heading.
  List<VersionRow>? versionRows(String planMd) =>
      throw UnimplementedError('tdd-stub');
  /// Where the Versions table and the steps' `version:` disagree.
  List<String> versionsTableIssues(
    Plan plan,
    String planMd,
    Map<String, PackageBaseline> baselines,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/versions_table_test.dart
    cases:
      - "versionRows reads package, from, to and step without backticks (A15)"
      - "accepts a table that matches every step's version: (A15)"
      - "reports a step version without a row and a row without a step (A15)"
      - "reports a row whose To differs from its step's version: (A15)"
      - "reports a From that is not the previous row's To or the baseline (A15)"
      - "reports a missing table when a step sets version: (A15)"
exemplar: tool/agentctl/test/chain/domain/review_batches_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/versions_table_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check reads plan.md's Versions table"
---
# 02-02 · Versions table

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/versions_table|Versions table]] ·
[[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

plan.md's `## Versions` table and the steps' `version:` say the same thing, starting from the
baseline (A15).

## Do

- `lib/src/plan/domain/versions_table.dart`: `VersionRow`, `versionRows` and
  `versionsTableIssues` of the stubs, exactly as the Versions table note says (parsing with
  `markdownSection` from `spec_text.dart`, its four messages, each prefixed
  `'${plan.dir}/plan.md: '`). Step versions come from `step.versions`.
- No table issue when no step sets `version:` and there is no table.
- Tests build plans in memory as 02-01's do (`demo` at baseline `0.1.0`); plan.md texts hold a
  `## Decisions` section, then `## Versions` with rows such as `| demo | 0.1.0 | 0.2.0 | 01-01 |`
  and `` | `demo` | `0.2.0` | `0.3.0` | `02-01` | ``.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't judge whether a row's step goes one semver step; 02-01 does that on the steps.
