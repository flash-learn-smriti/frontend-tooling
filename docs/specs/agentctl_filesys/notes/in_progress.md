---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# InProgress

`current.json`: what was running when the orchestrator last stopped, so a re-run resumes the
session.

Where it lives: `tool/agentctl/lib/src/orchestrator/ledger.dart`, `class InProgress`
(freezed in place by 04-12).

## Facts

- Keys in order: `chain, key, role, rung, attempt, session, model, effort, [savedAt]`
  (`savedAt` only when non-null, as UTC ISO). Written compact through `writeAtomic`.
- `fromJson` is lenient (`'${j[k]}'`, `(j['rung']! as num).toInt()`, `DateTime.tryParse`).
- `load(path)`, `save(path)`, `refresh(path, now)` and `clear(path)` stay on the class, taking
  `{FileStore files = const IoFileStore()}` after 02-01 and `Clock` through `readJson` after
  03-03; `_markGatePhase` in `ChainRun` writes one without `savedAt`.

## Decisions

D15.
