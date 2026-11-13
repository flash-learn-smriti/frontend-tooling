---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# IoProcessControl

The `dart:io` implementation of [[specs/agentctl_repo/notes/process_control|ProcessControl]].

Where it lives: `tool/agentctl/lib/src/workspace/data/io_process_control.dart` (01-07).

## Facts

- `const IoProcessControl(Clock clock)`, `@LazySingleton(as: ProcessControl)`.
- Stateless, so legacy classes may take `const IoProcessControl(SystemClock())` as a default (D16).

## Decisions

D15, D16.
