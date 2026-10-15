---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# FakeClock

The test `Clock`: starts at `DateTime.utc(2026)` (or `start`), `sleep` records and advances,
`advance(d)` moves it by hand.

Where it lives: `tool/agentctl/test/support/fake_clock.dart`, `extends Fake implements Clock`.

## Facts

- A `DateTime.utc(...)` prints `.000Z` (three fractional digits); the real clock prints six.
  Byte-pin tests use the fake, so literals end in `.000Z`.
- `FunctionClock(now, sleep)` (`test/support/function_clock.dart`) wraps a test's own
  functions where a test already has them.

## Decisions

D18, D22.
