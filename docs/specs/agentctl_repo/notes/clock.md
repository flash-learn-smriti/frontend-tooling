---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# Clock

Time for agentctl: `abstract interface class Clock { DateTime now(); Future<void> sleep(Duration
duration); }`.

Where it lives: `tool/agentctl/lib/src/workspace/domain/clock.dart`; `SystemClock` in
`tool/agentctl/lib/src/workspace/data/system_clock.dart`; `FakeClock` in
`tool/agentctl/test/support/fake_clock.dart`.

## Facts

- `SystemClock` (`const`, `@LazySingleton(as: Clock)`): `DateTime.now()` and
  `Future<void>.delayed`.
- `FakeClock({DateTime? start})`: `now()` starts at `start` (default `DateTime.utc(2026)`),
  `sleep(d)` records `d` in `slept` and advances `now()` by it, `advance(d)` moves it by hand.
- Replaces the loose `DateTime Function() now` and `Future<void> Function(Duration) sleep`
  parameters of `ChainRun`, `InfraRetry` and `StatusFile`, and `DateTime.now()` in `ChainRun`,
  the supervisor's kill loop and the `ClaudeCli` watchdog (D12); the rest goes with the follow-up
  feature. Test helpers keep their `now:`/`sleep:` parameter names and build a `FunctionClock`
  (`test/support/function_clock.dart`) from them, so call sites and time semantics don't change.
- `test/supervision_test.dart` keeps `SystemClock`: a `FakeClock` never trips the idle watchdog.
- `Timer`s (the `ClaudeCli` watchdog, the `IoShell` timeout) stay real timers.

## Decisions

D12.
