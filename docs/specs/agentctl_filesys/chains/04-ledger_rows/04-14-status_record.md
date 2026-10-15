---
id: 04-14
title: "StatusRecord"
packages: [tool/agentctl]
tdd: strict
decisions: [D14, D22, D28]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/entities/status_record.dart
stubs: |
  // tool/agentctl/lib/src/chain/domain/entities/status_record.dart — freezed
  @Freezed(fromJson: false, toJson: false) abstract class StatusRecord with _$StatusRecord {
    const StatusRecord._();
    const factory StatusRecord({required int pid, required DateTime since, String? chain, String? key, String? role, String? model, String? state, DateTime? until, required DateTime lastEvent}) = _StatusRecord;
    factory StatusRecord.fromJson(Map<String, Object?> j) => throw UnimplementedError('tdd-stub');
    /// pid, since, chain, key, role, model, state, until, last_event — nulls omitted.
    Map<String, Object?> toJson() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/domain/entities/status_record_test.dart
    cases:
      - "toJson writes pid, since, chain, key, role, model, state, until, last_event in that order (A15)"
      - "toJson omits every null field (A15)"
      - "dates are written as UTC ISO strings (A15)"
      - "fromJson reads a full record and round-trips (A15)"
      - "fromJson tolerates missing pid, dates and fields with defaults (A15)"
      - "copyWith with until null clears it (A15)"
passes_at_red: ["copyWith with until null clears it (A15)"]
exemplar: tool/agentctl/test/github/data/models/github_dtos_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/domain/entities/status_record_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): StatusRecord"
---
# 04-14 · StatusRecord

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/status_record|StatusRecord]] · [[specs/agentctl_filesys/notes/byte_identity|byte identity]].

## Goal

`status.json` has a typed content with a fixed key order (A15).

## Do

- The file of `stubs:` with hand-written `toJson` (fixed order, `if (x != null)` per optional key, dates `.toUtc().toIso8601String()`) and `fromJson` (`(j['pid'] as num?)?.toInt() ?? 0`, `DateTime.tryParse('${j[k]}')` with `since`/`lastEvent` falling back to `DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)`, strings as `j[k] as String?`).
- Generated part committed; codegen run before the self-check.

## Don't

- Don't wire it into `StatusFile` yet (04-15).
