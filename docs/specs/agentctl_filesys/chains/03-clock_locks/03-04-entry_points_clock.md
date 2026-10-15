---
id: 03-04
title: "agentctl.dart and the feature lifecycle on Clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D18]
read: []
files:
  - tool/agentctl/lib/agentctl.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/launcher_test.dart test/feature_finish_test.dart test/publish_plan_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(']
commit: "refactor(agentctl): entry point and feature lifecycle on Clock"
---
# 03-04 · agentctl.dart and the feature lifecycle on Clock

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/system_clock|SystemClock]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The `now` the commands stamp into specs and the status render, and publish-plan's board dates, read the clock (A8).

## Do

- `agentctl.dart` `run`: `final clock = GetIt.instance<Clock>();` after `configureDependencies(GetIt.instance)` (move the configure call above the first use if needed) and `final now = clock.now();`; the `status` command renders with `now: clock.now().toUtc()`; the `ClaudeCli` there already takes `const SystemClock()` — pass `clock` instead.
- `feature.dart`: the publish-plan function that computes `today` takes `{Clock clock = const SystemClock()}` and uses `clock.now()`; `agentctl.dart` passes its `clock`.
- Tests that assert a date may pass a `FakeClock` (setup only).

## Don't

- Don't change the UTC/local choice of any stamp: `newSpec`/`progress` get the local `now` as today, the status render a UTC one.
