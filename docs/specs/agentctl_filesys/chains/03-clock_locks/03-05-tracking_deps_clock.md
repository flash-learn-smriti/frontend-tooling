---
id: 03-05
title: "Tracking and deps on Clock"
packages: [tool/agentctl]
tdd: refactor
decisions: [D18]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/tracking.dart
  - tool/agentctl/lib/src/commands/deps.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/tracking_test.dart test/deps_test.dart"
forbid: ['\bprint\(', 'DateTime\.now\(']
commit: "refactor(agentctl): tracking and deps on Clock"
---
# 03-05 · Tracking and deps on Clock

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/system_clock|SystemClock]] · [[specs/agentctl_filesys/notes/store_defaults|store defaults]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The last two `DateTime.now()` sites outside the clock adapter are gone: the chain start date in tracking and the resolve stamp in deps read the clock (A8).

## Do

- `tracking.dart`: the function computing `today` takes `{Clock clock = const SystemClock()}`; `DateTime.utc(today.year, today.month, today.day)` from `clock.now()`.
- `deps.dart` `markResolved` (and whatever calls it from the `deps` command entry) takes `{Clock clock = const SystemClock()}`; `setModified(path, clock.now())`.
- Tests may pass a `FakeClock` (setup only). After this step `grep -rn 'DateTime.now(' tool/agentctl/lib` hits only `workspace/data/system_clock.dart`.

## Don't

- Don't change the default chain start rule (today at UTC midnight).
