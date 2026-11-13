---
id: 02-06
title: "plan-check measures from the merge-base"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/plan_rules.dart
  - tool/agentctl/lib/src/plan/presentation/plan_check.dart
stubs: |
  // lib/src/plan/domain/plan_rules.dart
  /// [planIssues] measured from [packageBaselines].
  Future<List<String>> planIssuesAtBase(
    Workspace ws,
    Plan plan, {
    Budgets? budgets,
    required ConfigRepositoryInterface config,
  }) => throw UnimplementedError('tdd-stub');
  // lib/src/plan/presentation/plan_check.dart — now async
  Future<GateResult> planCheck(Workspace ws, String topic, {required ConfigFiles configFiles});
tests:
  - file: tool/agentctl/test/plan/presentation/plan_check_test.dart
    cases:
      - "accepts chain 01's version after chain 01 bumped the pubspec on the feature branch (A16)"
      - "reports a version that is not one step from the merge-base (A13, A16)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/presentation/plan_check_test.dart test/plan_format2_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): plan-check measures versions from the merge-base"
---
# 02-06 · plan-check at the merge-base

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

`just plan-check` keeps accepting a plan whose earlier chains already bumped the pubspecs (A16).

## Do

- `plan_rules.dart`: `planIssuesAtBase` of the stubs returns
  `planIssues(ws, plan, budgets: budgets, config: config, baselines: await packageBaselines(ws, plan))`
  for `plan.format >= 3`, and plain `planIssues(…)` (no git) for older plans.
- `plan_check.dart`: `planCheck` becomes `async` and calls `planIssuesAtBase` in place of
  `planIssues`; its result is unchanged otherwise. `PlanCheckCommand.gate()` already awaits it.
- Test-writer: the two existing `planCheck(` calls (`test/workflow_git_test.dart:35`,
  `test/plan_format2_test.dart:39`) gain `await` (their tests become `async`), nothing else.
- Tests on `Fixture.create()` with an origin whose `dev` is the initial commit (as 02-04's do);
  plan.md is format 3 with `| demo | 0.1.0 | 0.2.0 | 01-01 |`, 01-01 carries `version: 0.2.0`;
  then commit `demo` at `0.2.0` → `planCheck` ok. The second case plans `0.3.0` (row and step)
  with the branch at `0.2.0` → not ok, an issue containing `not one step from 0.1.0`.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change `preflight.dart` or `publish_plan.dart`; 02-07 and 02-08 do.
