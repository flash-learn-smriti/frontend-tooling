---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# HaltRecord

`halt-NN.json`: what a halt was about and the head/tree/plan hashes at the time, so a re-run
with nothing changed stops at once.

Where it lives: `tool/agentctl/lib/src/orchestrator/halt_memory.dart`, `class HaltRecord`
(freezed in place by 04-13).

## Facts

- Keys always, in order: `key, where, reason, head, tree, plan, report, exhausted, overridable`;
  the last two bools (`overridable` defaults false). Compact JSON through `writeAtomic`.
- `fromJson` casts strings with `as String` and bools with `== true`.
- `save(path)` and `load(path, {log})` stay on the class with a store default; `matches(HaltState)`
  stays.

## Decisions

D15.
