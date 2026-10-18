---
tags:
  - spec-note
topic: break_chain_runner
kind: entity
---
# RunStateStore

The one mutable cell holding the run's [[specs/break_chain_runner/notes/run_state|RunState]]; every collaborator shares
the one instance (a run-scope singleton). In `run_state.dart` beside `RunState`.

## Facts

- API: `RunStateStore(RunState initial)`, `RunState get value`,
  `void update(RunState Function(RunState) change)`.
- Not freezed.

## Decisions

D13
