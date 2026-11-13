---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# FunctionClock

A `Clock` over a test's own `now` and `sleep` functions, so a test helper that took them keeps its exact time semantics.

Where it lives: `tool/agentctl/test/support/function_clock.dart` (07-04).

## Facts

- `FunctionClock(DateTime Function() now, Future<void> Function(Duration) sleep) implements Clock`.
- Used where tests passed `now:`/`sleep:` to `ChainRun`, `InfraRetry` or `StatusFile` (a fixed time, a non-advancing sleep, a mutable variable): a [[specs/agentctl_repo/notes/fake_clock|FakeClock]] would change those semantics.

## Decisions

D12, D13.
