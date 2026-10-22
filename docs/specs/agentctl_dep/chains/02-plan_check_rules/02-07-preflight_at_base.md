---
id: 02-07
title: "Preflight measures from the merge-base"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/preflight.dart
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_test.dart
    cases:
      - "preflight accepts chain 01's version after chain 01 bumped the pubspec on the feature branch (A16)"
      - "preflight refuses a version that is not one step from the merge-base (A13, A16)"
exemplar: tool/agentctl/test/chain/presentation/phases/snap_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/run/preflight_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): preflight measures versions from the merge-base"
---
# 02-07 · Preflight at the merge-base

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

A chain run's preflight accepts a format-3 plan whose earlier chains already bumped the
pubspecs, and refuses one whose versions don't go one step from `dev` (A13, A16).

## Do

- `preflight.dart`: `Preflight.preflight` calls `await planIssuesAtBase(ws, plan, budgets: budgets, config: …)`
  in place of `planIssues(…)`; the `GateError` it throws is unchanged.
- Tests in `preflight_test.dart` on `chainFixture()`: push `dev` first
  (`git push -q origin HEAD:dev`), then write plan.md as format 3 with
  `| demo | 0.1.0 | 0.2.0 | 01-01 |`, give 01-01 `version: 0.2.0`, commit `demo` at `0.2.0`, push
  `feat-topic`, then `chainRun(f, paths, runner: FakeRunner((spec) => defaultAgent(f, spec)), gates: FakeGates(), gh: FakeGitHub()).run()`
  completes with 0. The refusal plans `0.3.0` with the branch at `0.2.0` and expects
  `throwsA(isA<GateError>())` whose message contains `plan-check failed` and
  `not one step from 0.1.0`, as the file's human-chain refusal test asserts its error.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change `planIssues` or the harness in `test/support/`.
