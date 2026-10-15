---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# SystemClock

The real `Clock`: `DateTime.now()` and `Future.delayed`.

Where it lives: `tool/agentctl/lib/src/workspace/data/system_clock.dart`, `const`,
`@LazySingleton(as: Clock)`.

## Facts

- The allowed default of a legacy class's `Clock clock = const SystemClock()` parameter
  (agentctl_repo D16); a `DateTime.now()` anywhere else is what the direct-io rule flags.
- See [[specs/agentctl_repo/notes/clock|Clock]].

## Decisions

D18, D23.
