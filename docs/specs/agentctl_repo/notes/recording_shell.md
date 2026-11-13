---
tags:
  - spec-note
topic: agentctl_repo
kind: component
---
# RecordingShell

The `Shell` test double that records `(exe, args)`, env, cwd, timeout and `@INPUT` contents and replies by matcher.

Where it lives: `test/_recording_shell.dart` today; `tool/agentctl/test/support/recording_shell.dart` from 01-06.

## Facts

- `extends Fake implements Shell`, same `on`/`onCall`/`onEach` API ([[specs/agentctl_repo/notes/test_support|test support]]).

## Decisions

D13.
