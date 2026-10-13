---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# InfraRetry

Retries an operation that failed like an outage, with 5/15/45/120 s delays under a 30-minute budget.

Where it lives: `tool/agentctl/lib/src/orchestrator/retry.dart`, `class InfraRetry`.

## Facts

- `run(what, op)` retries a transient thrown error and throws `InfraFailure` when spent; `display(body)` caps the tries at two.
- Gains `runEither` (01-03, [[specs/agentctl_repo/notes/failure_bridge|failure bridge]]) and a `Clock` instead of `sleep`/`now` (07-06).
- `ChainRun` gets it injected in 07-05 (as `infra`); it is registered lazily in the run scope.

## Decisions

D6, D12.
