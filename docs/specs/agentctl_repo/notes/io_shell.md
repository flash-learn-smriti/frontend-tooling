---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# IoShell

The `dart:io` implementation of `Shell`.

Where it lives: `tool/agentctl/lib/src/shell.dart` today; `tool/agentctl/lib/src/workspace/data/io_shell.dart` from 01-06.

## Facts

- Kills a timed-out group through [[specs/agentctl_repo/notes/process_control|ProcessControl]] from 01-08.
- Built only by the entry points and tests.

## Decisions

D15, D16.
