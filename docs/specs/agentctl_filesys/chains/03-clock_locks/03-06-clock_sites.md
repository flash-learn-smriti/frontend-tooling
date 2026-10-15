---
id: 03-06
title: "Every stamp reads the clock"
packages: [tool/agentctl]
tdd: characterize
decisions: [D18]
read: []
files: []
tests:
  - file: tool/agentctl/test/orchestrator/clock_sites_test.dart
    cases:
      - "readJson quarantines a damaged file under the FakeClock's microseconds (A8)"
      - "RunLock.acquire writes started from the FakeClock (A8)"
      - "InProgress.refresh writes savedAt from the given now (A8)"
      - "the default chain start in tracking is the FakeClock's day at UTC midnight (A8)"
      - "deps markResolved sets the lock's mtime to the FakeClock's now (A8)"
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/clock_sites_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): every stamp reads the clock"
---
# 03-06 · Every stamp reads the clock

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/fake_clock|FakeClock]] · [[specs/agentctl_filesys/notes/in_progress|InProgress]] · [[specs/agentctl_filesys/notes/run_lock|RunLock]].

## Goal

A8 is pinned once the clock migration is complete: with a `FakeClock` every timestamp agentctl writes is the fake's.

## Do

- Each case passes a `FakeClock(start: DateTime.utc(2026, 3, 4, 5, 6, 7))` to the function under test (`readJson(..., clock:)`, `RunLock.acquire(..., clock:)`, `InProgress.refresh(path, clock.now())`, the tracking start-date function, `markResolved(..., clock:)`) and asserts the written value or mtime; every case must pass at red — a failing one is a site the migration missed, to fix by hand.
- No `lib/` change.

## Don't

- Don't change any `lib/` file or loosen a case: a failure is a missed `DateTime.now()`.
