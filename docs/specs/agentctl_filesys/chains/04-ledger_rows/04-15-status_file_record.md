---
id: 04-15
title: "StatusFile on StatusRecord"
packages: [tool/agentctl]
tdd: strict
decisions: [D14, D22]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/status.dart
stubs: |
  // added to StatusFile; the map-typed read(path) and renderStatus(Map) stay
  static StatusRecord? load(String path, {FileStore files = const IoFileStore()}) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/orchestrator/status_file_record_test.dart
    cases:
      - "after update(chain, state) then update(key, role, model) the file's keys are pid, since, chain, key, role, model, state, last_event (A15)"
      - "until is written only by the update that gives it and dropped by the next (A15)"
      - "load reads back the record update wrote (A15)"
      - "touch rewrites only last_event, at most every heartbeat (A15)"
passes_at_red: ["until is written only by the update that gives it and dropped by the next (A15)"]
exemplar: tool/agentctl/test/state_file_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/orchestrator/status_file_record_test.dart test/supervision_test.dart"
forbid: ['\bprint\(', '_fields']
commit: "feat(agentctl): StatusFile keeps a StatusRecord"
---
# 04-15 · StatusFile on StatusRecord

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/status_file|StatusFile]] · [[specs/agentctl_filesys/notes/status_record|StatusRecord]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

`status.json` is written from a `StatusRecord` in the fixed order (A15) — the one byte change of the feature.

## Do

- `StatusFile` holds `StatusRecord? _record` instead of `_fields`; `update` builds the next record (`copyWith` on the previous one or a fresh one) setting `pid`, `since`, each given field, `until` only when given (else null), then `_write`; `touch` keeps its heartbeat rule and only moves `lastEvent`; `_write` is `writeAtomic(path, jsonEncode(record.toJson()), files: files)`.
- `load` via `readJson(path, StatusRecord.fromJson, files: files)`; `read(path)` (raw map) and `renderStatus(Map, …)` keep their signatures — `agentctl.dart`'s `status` command doesn't change.
- The key-order case reads the raw file text and decodes its key list; `test/supervision_test.dart`'s `status file` group keeps passing (it compares maps, order-blind).

## Don't

- Don't keep a map anywhere in `StatusFile`; the `forbid` on `_fields` pins it.
- Don't change `renderStatus` or the heartbeat interval.
