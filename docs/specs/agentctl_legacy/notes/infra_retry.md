---
tags:
  - spec-note
topic: agentctl_legacy
kind: entity
---
# InfraRetry

Retries a git, `gh` or `pub get` call that failed for an infrastructure reason, then raises an
`InfraFailure`.

Where it lives: `tool/agentctl/lib/src/orchestrator/retry.dart` today,
`tool/agentctl/lib/src/workspace/domain/retry.dart` from 13-05.

## Facts

- `InfraRetry({Clock clock = const SystemClock(), …})` until 09-06 makes `clock` required.
- A test builds one as `InfraRetry(clock: const SystemClock())` (or its `FakeClock`) from chain 07 on,
  so 09-06 has fewer calls to touch.
- A `GitRepository` is built over one: `GitRepository(ws, InfraRetry(...))`.

## Decisions

D14, D22.
