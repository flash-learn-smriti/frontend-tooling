---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# ProcessControl

Signals and probes on OS processes: `abstract interface class ProcessControl`.

Where it lives: `tool/agentctl/lib/src/workspace/domain/process_control.dart`;
`IoProcessControl` in `tool/agentctl/lib/src/workspace/data/io_process_control.dart`.

## Facts

- `Future<void> killGroup(int pid, {Duration grace = const Duration(seconds: 5)})`: today's
  top-level `killGroup` (TERM to the group, poll every 100 ms, KILL after `grace`, `killPid`
  fallback when there is no group).
- `bool isAlive(int pid)`: today's `processAlive` (`kill -0`, synchronous).
- `Future<bool> nestedUsernsBlocked()`: today's `probeNestedUserns`.
- `Future<Either<Failure, int>> userId()`: `id -u`; `Left(Failure.process('id -u', code,
  stderr))` on failure.
- `IoProcessControl(Clock clock)`, `@LazySingleton(as: ProcessControl)`, calls `dart:io`
  `Process` directly: it sits below `Shell`, which uses it to kill a timed-out group.

## Decisions

D15.
