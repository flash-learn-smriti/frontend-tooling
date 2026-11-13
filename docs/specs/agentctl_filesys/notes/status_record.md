---
tags:
  - spec-note
topic: agentctl_filesys
kind: entity
---
# StatusRecord

The content of `status.json`, freezed, with a fixed key order — the one file whose bytes
change in this feature.

Where it lives: `tool/agentctl/lib/src/chain/domain/entities/status_record.dart`.

## Facts

- `const factory StatusRecord({required int pid, required DateTime since, String? chain, String? key, String? role, String? model, String? state, DateTime? until, required DateTime lastEvent})`.
- `toJson()` writes `pid, since, chain, key, role, model, state, until, last_event` in that
  order, skipping null fields; dates as `.toUtc().toIso8601String()`. `fromJson` reads them
  back (`DateTime.tryParse`; a missing `pid` is `0`).
- `StatusFile.update` builds the next record from the previous one (`copyWith`), always
  setting `pid` and `since`, clearing `until` unless given, and keeping an unset field's
  previous value; `touch` only moves `lastEvent`. `StatusFile.read(path)` keeps returning the
  raw map (tests), `StatusFile.load(path)` the record; `renderStatus` keeps taking a map.

## Decisions

D14.
