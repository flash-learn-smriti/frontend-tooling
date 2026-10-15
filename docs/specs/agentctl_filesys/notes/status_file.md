---
tags:
  - spec-note
topic: agentctl_filesys
kind: component
---
# StatusFile

Writes `status.json` for `agentctl status`: what the run is doing, with a heartbeat at most
every 30 seconds.

Where it lives: `tool/agentctl/lib/src/orchestrator/status.dart`.

## Facts

- Today a `LinkedHashMap` `_fields` whose key order depends on update history; after 04-15 it
  holds a [[specs/agentctl_filesys/notes/status_record|StatusRecord]].
- `update({chain, key, role, model, state, until})` sets `pid` and `since`, drops `until`
  unless given, keeps every unset field; `touch()` writes `last_event` at most every
  `heartbeat` and calls `onWrite`; `read(path)` is `readJson(path, (j) => j)`.
- Already takes a `Clock`; the `onWrite` in `entry.dart` calls `InProgress.refresh` with
  `DateTime.now()` until 03-03.

## Decisions

D14, D18.
