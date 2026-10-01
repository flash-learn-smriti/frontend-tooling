---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# UtcDateTimeConverter

`packages/flash_card/lib/src/scheduler/utc_date_time_converter.dart`: `implements JsonConverter<DateTime, String>`.

- `toJson`: `object.toUtc().toIso8601String()` — microsecond precision on the VM.
- `fromJson`: appends `Z` when the string has no zone, then `DateTime.parse(...).toUtc()`.
- So `fromJson(toJson(d)) == d` should hold for any UTC `d` (A33); a non-UTC input comes back as the same instant in UTC.
