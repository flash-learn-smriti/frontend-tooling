---
tags:
  - spec-note
topic: agentctl_repo
kind: entity
---
# GateError

The exception a gate or the orchestrator throws for a failure a human reads; `transient` marks an outage.

Where it lives: `tool/agentctl/lib/src/result.dart`, `class GateError implements Exception`.

## Facts

- `Failure.gate(text, isTransient)` carries its exact text; `orThrow()` rethrows it ([[specs/agentctl_repo/notes/failure_bridge|failure bridge]]).
- Its message reaches gate JSON (`error`), halt reports and exit code 2 at the top level, so the text never changes.

## Decisions

D5, D6.
