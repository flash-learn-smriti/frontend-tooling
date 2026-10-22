---
id: 02-08
title: "publish-plan measures from the merge-base"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/publish_plan.dart
tests:
  - file: tool/agentctl/test/publish_plan_test.dart
    cases:
      - "publish-plan refuses a version that is not one step from the merge-base (A13, A16)"
exemplar: tool/agentctl/test/chain/presentation/phases/snap_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/publish_plan_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): publish-plan measures versions from the merge-base"
---
# 02-08 · publish-plan at the merge-base

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

`publish-plan` judges a format-3 plan's versions from `dev`, as `plan-check` does (A13, A16).

## Do

- `publish_plan.dart`: `publishPlan` calls `await planIssuesAtBase(ws, plan, config: …)` in place
  of `planIssues(…)`; the refusal it returns is unchanged.
- One case in `publish_plan_test.dart`, set up as that file's other cases (`FakeGitHub`, the
  requirements naming issue #5), plus an origin whose `dev` is the initial commit, a format-3 plan with `| demo | 0.1.0 | 0.3.0 | 01-01 |` and
  01-01 `version: 0.3.0`, `demo` committed at `0.2.0` → `ok` false, summary
  `plan-check failed`, an issue containing `not one step from 0.1.0`.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change anything publish-plan does after its plan check.
