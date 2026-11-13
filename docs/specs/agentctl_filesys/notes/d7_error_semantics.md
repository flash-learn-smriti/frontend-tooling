---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D7
---
# D7 · Error semantics

A failing op is `Left(Failure.fileSystem(path, reason))`, `reason` the `OSError` message (`e.osError?.message ?? e.message`); `orThrow()` makes it `GateError('<path>: <reason>')`. Behaviour changes, all on failure paths: an fs exception that escaped uncaught today surfaces as that `GateError`; the secret-scan text carries the OS message (`Permission denied`) where it carried Dart's `Cannot open file`; invalid YAML in `config.yaml` is a `Failure.parse` instead of an uncaught yaml exception. Every other site that catches `FileSystemException`/`PathNotFoundException` today folds the `Left` and keeps its text (A13). *(planner, plan-critic)*
