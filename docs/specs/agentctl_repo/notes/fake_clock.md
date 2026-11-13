---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# FakeClock

The test clock.

Where it lives: `tool/agentctl/test/support/fake_clock.dart` (01-04).

## Facts

- See [[specs/agentctl_repo/notes/clock|Clock]]: `now()` from a start time, `sleep(d)` records `d` in `slept` and advances; `advance(d)`.
- Test helpers build one from their `now:`/`sleep:` parameters, so call sites don't change.

## Decisions

D12, D13.
