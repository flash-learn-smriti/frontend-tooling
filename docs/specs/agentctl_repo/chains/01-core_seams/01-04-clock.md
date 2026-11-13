---
id: 01-04
title: "Clock and SystemClock"
packages: [tool/agentctl]
tdd: strict
decisions: [D12, D11, D13]
read: []
files:
  - tool/agentctl/lib/src/workspace/domain/clock.dart
  - tool/agentctl/lib/src/workspace/data/system_clock.dart
stubs: |
  // tool/agentctl/lib/src/workspace/domain/clock.dart
  abstract interface class Clock { DateTime now(); Future<void> sleep(Duration duration); }
  // tool/agentctl/lib/src/workspace/data/system_clock.dart
  @LazySingleton(as: Clock)
  class SystemClock implements Clock {
    const SystemClock();
    @override DateTime now() => throw UnimplementedError('tdd-stub');
    @override Future<void> sleep(Duration duration) => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/workspace/data/system_clock_test.dart
    cases:
      - "SystemClock.now lies between two DateTime.now reads around it (A9)"
      - "SystemClock.sleep waits at least the given duration (A9)"
      - "the container resolves Clock to a SystemClock (A7)"
passes_at_red:
  - "the container resolves Clock to a SystemClock (A7)"
exemplar: tool/agentctl/test/core/di/injection_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/workspace/data/system_clock_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): Clock and SystemClock"
---
# 01-04 · Clock and SystemClock

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/clock|Clock]] · [[specs/agentctl_repo/notes/test_support|test support]] · [[specs/agentctl_repo/notes/run_scope|run scope]].

## Goal

Time has one seam ([[specs/agentctl_repo/notes/clock|Clock]]), registered in the container.

## Do

- The two files of `stubs:`; the annotation is written at red so the container case can run.
- The test-writer also adds `test/support/fake_clock.dart` (`FakeClock` as the note says) and `test/support/mocks.dart` with `class MockClock extends Mock implements Clock {}`; nothing uses them yet.
- Run `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl` from the repo root after changing an annotation, before your self-check; the generated files are committed.

## Don't

- Don't replace any `DateTime.now()` in legacy code yet (06-07, 07-04, 07-06).
- Don't depend on `package:clock`.
