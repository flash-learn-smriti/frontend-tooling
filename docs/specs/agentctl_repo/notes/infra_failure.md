---
tags:
  - spec-note
topic: agentctl_repo
kind: entity
---
# InfraFailure

A `GateError` thrown when retries ran out: `"<what>: still failing after retries: <lastError>"`.

Where it lives: `tool/agentctl/lib/src/orchestrator/retry.dart`, `class InfraFailure extends GateError`.

## Facts

- `Failure.infra(what, lastError)` carries it; `orThrow()` rethrows it ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).
- `ChainRun` turns it into an infra halt (`GitHub unreachable` when `what` starts with `gh `).

## Decisions

D5, D6.
