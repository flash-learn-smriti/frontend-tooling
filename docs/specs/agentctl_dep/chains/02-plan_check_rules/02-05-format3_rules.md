---
id: 02-05
title: "planIssues runs the format-3 rules"
packages: [tool/agentctl]
tdd: strict
decisions: [D5, D22, D25]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/format3_rules.dart
  - tool/agentctl/lib/src/plan/domain/plan_rules.dart
stubs: |
  // lib/src/plan/domain/format3_rules.dart
  /// Every format-3 rule over [plan].
  List<String> format3Issues(
    Plan plan, {
    required String planMd,
    required Map<String, PackageBaseline> baselines,
    required Set<String> workspacePackages,
  }) => throw UnimplementedError('tdd-stub');
  // lib/src/plan/domain/plan_rules.dart — planIssues gains a parameter; not a tdd-stub
  List<String> planIssues(
    Workspace ws,
    Plan plan, {
    Budgets? budgets,
    required ConfigRepositoryInterface config,
    Map<String, PackageBaseline>? baselines,
  });
tests:
  - file: tool/agentctl/test/plan/domain/format3_rules_test.dart
    cases:
      - "a format 3 plan reports a deps shape issue with its step's path (A10)"
      - "a format 3 plan reports a missing version, and a missing Versions table once a step sets one (A13, A15)"
      - "accepts a format 3 plan whose steps and Versions table agree (A15)"
      - "a format 2 plan without the keys has no new issue (A13)"
      - "a format 2 step with version: or deps: is told to set format: 3"
      - "without baselines the rules read the working tree's pubspecs (A16)"
passes_at_red:
  - "a format 2 plan without the keys has no new issue (A13)"
  - "accepts a format 3 plan whose steps and Versions table agree (A15)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/format3_rules_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): format 3 plans get the version and dependency rules"
---
# 02-05 · Format 3 in planIssues

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/format_3|format 3]] ·
[[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

`planIssues` reports the format-3 rules for format-3 plans, rejects the new keys in format-2
plans and leaves format 2 otherwise unchanged (A10, A13, A15, A16).

## Do

- `format3_rules.dart`: `format3Issues` of the stubs, as the format 3 note says (shape issues
  prefixed `'${step.path}: '`; the other rules prefix their own).
- `plan_rules.dart`: `planIssues` gains `baselines`. For `plan.format >= 3` it adds
  `format3Issues(plan, planMd: ws.read('${plan.dir}/plan.md'), baselines: baselines ?? <working tree>, workspacePackages: <root workspace names>)`.
  The working tree baselines are `PackageBaseline.fromPubspec(ws.read('$dir/pubspec.yaml'))`
  for each named package with a `ws.packageDir`, rights only. Workspace names are the basenames
  of the root `pubspec.yaml`'s `workspace:` list, `{}` when it has no list or there is no file.
- For `plan.format < 3`, add the format 3 note's message once per step whose `fields` has
  `version` or `deps`. Every existing call site still compiles unchanged.
- Tests on `Fixture.create()` with `planIssuesOf(f)` from `test/_fixture.dart`; format-3 cases
  write plan.md as `plan2` with `format: 3` plus a `## Versions` table, and steps from
  `stepFile2(fields: {...})` with `'version': '0.2.0'` on 01-01. The working-tree case leaves
  `demo` at `0.1.0` (no issue), then writes `version: 0.2.0` into its pubspec uncommitted and
  expects `not one step from 0.2.0`. The missing-version case and the missing-table case are two
  plans in that one test: 01-01 without `version:` (and no table), then 01-01 with it and no table.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change any format-2 rule or the fixture helpers in `test/_fixture.dart`.
- Don't read git here; 02-06 passes merge-base baselines.
