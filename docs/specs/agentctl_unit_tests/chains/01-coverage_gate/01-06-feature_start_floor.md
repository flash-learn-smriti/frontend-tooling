---
id: 01-06
title: "feature-start records the floor"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D12]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/feature_start.dart
tests:
  - file: tool/agentctl/test/lifecycle_test.dart
    cases:
      - "--self-hosting measures tool/agentctl's line coverage in the worktree after pub get and writes coverage_floor into the requirements frontmatter (A10)"
      - "the floor is committed as docs(selfhost): agentctl coverage floor and pushed to feat-selfhost (A10)"
      - "a failing agentctl suite stops feature-start naming the failure and writes no floor (A10)"
      - "without --self-hosting there is no coverage run and no coverage_floor (A10)"
passes_at_red:
  - "without --self-hosting there is no coverage run and no coverage_floor (A10)"
exemplar: tool/agentctl/test/self_hosting_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/lifecycle_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): feature-start records a self-hosted feature's coverage floor"
---
# 01-06 · feature-start records the floor

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]] ·
[[specs/agentctl_unit_tests/notes/line_coverage|line coverage]].

## Goal

A self-hosted feature starts with its floor in the spec, measured on the code it branched from
(A10).

## Do

- `feature_start.dart` `featureStart`: when `selfHosting`, after the `flutter pub get` / `just
  codegen` / `just format` loop and the regenerate commit, run `measureCoverage(wtWs,
  'tool/agentctl')` (`gates/domain/coverage.dart`). Not ok: `throw GateError('agentctl coverage
  failed: <summary>')`. Ok: write `setFrontmatterValue(<requirements>, 'coverage_floor',
  (<percent>).toStringAsFixed(1))` into `$spec/requirements.md` of the worktree, commit it
  `docs($topic): agentctl coverage floor` with trailers `{'Topic': topic, 'Phase': 'plan'}` and
  scope `$spec/`, push the branch, and `say('✔ coverage_floor: <p> (tool/agentctl line coverage)')`.
- Update the doc comment of `featureStart` to name the floor.
- Measure only when the worktree's requirements.md has no `coverage_floor` yet
  (`frontmatterNumber`), so a re-run of feature-start never lowers the floor.
- Test-writer, group `feature-start --self-hosting`, in its `setUp`: write
  `tool/agentctl/pubspec.yaml` (`name: agentctl`, no Flutter) and add `coverage/` to the
  fixture's `.gitignore` before the commit pushed to `dev`; make the RecordingShell answer
  `dart test` with one passing JSON test (as `test/flutter_tests_test.dart`'s `_events` builds it)
  and write `tool/agentctl/coverage/lcov.info` in the worktree (881 of 1000 lines hit). Check the
  run's directory through `shell.cwds`.
- Cases: the committed requirements hold `coverage_floor: 88.1` beside `self_hosting: true`, and
  the latest commit touching it is `docs(selfhost): agentctl coverage floor`. The failing case
  answers exit 1 with a failing test and expects a GateError containing `agentctl coverage
  failed` and no `coverage_floor` in the committed file. The flag-less case runs `featureStart`
  without `selfHosting` (no `dart test` in `shell.calls`). The existing case "the self_hosting key
  is in the requirements commit feature-start makes (A3)" finds that commit by subject
  (`git log --format=%s` contains `docs(selfhost): requirements`) instead of `committed()`'s
  latest; its name stays.

## Don't

- Don't measure in the main checkout: the worktree is the code the feature starts from.
- Don't change the requirements commit or the regenerate commit; the floor is its own commit.
