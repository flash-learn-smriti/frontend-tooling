---
id: 05-04
title: flash_card JSON round trips
goal: G10
packages: [flash_card]
tdd: characterize
workspace_red_ok: false
decisions: [D25, D28]
read: [packages/flash_card/AGENTS.md, packages/flash_card/lib/src/database/converters/json_converters.dart, packages/flash_card/lib/src/database/variant_content.dart, packages/flash_card/lib/src/scheduler/utc_date_time_converter.dart, packages/flash_card/lib/src/scheduler/fsrs_card.dart, packages/fuzz_support/AGENTS.md, docs/guides/testing.md]
tests:
  - file: packages/flash_card/test/src/database/converters/json_converters_property_test.dart
    cases:
      - "StringListConverter round-trips any list of strings (A33)"
      - "DoubleListConverter round-trips any list of finite doubles (A33)"
      - "DurationListConverter round-trips any list of whole-millisecond durations (A33)"
      - "EasyDayListConverter round-trips any list of easy-day levels (A33)"
      - "JsonMapConverter round-trips any JSON map of strings, numbers, booleans, nulls and nested lists (A33)"
  - file: packages/flash_card/test/src/scheduler/utc_date_time_converter_property_test.dart
    cases:
      - "UtcDateTimeConverter round-trips any UTC date-time to the microsecond (A33)"
  - file: packages/flash_card/test/src/database/variant_content_property_test.dart
    cases:
      - "VariantContent survives toJson then fromRow for every variant type (A33)"
  - file: packages/flash_card/test/src/scheduler/fsrs_json_property_test.dart
    cases:
      - "FsrsCard survives toJson then fromJson (A33)"
      - "ReviewLog survives toJson then fromJson (A33)"
verify: ["cd packages/flash_card && flutter test --no-pub test/src/database/converters test/src/scheduler test/src/database/variant_content_property_test.dart"]
forbid: []
commit: "test(flash_card): JSON round-trip properties"
---
# 05-04 · flash_card round trips

Part of [[specs/orchestrator_v3/plan|plan]] · goal G10 · a [[specs/orchestrator_v3/notes/characterize|characterize]] step using [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

Everything flash_card stores as JSON comes back exactly as it went in, for any value — pinned before later changes can break it.

## Do

- Bump `packages/flash_card/pubspec.yaml` `version:` 0.15.4 → 0.15.5; add `fuzz_support: any` under `dev_dependencies`.
- Converters (import `package:flash_card/src/database/converters/json_converters.dart`): `fromSql(toSql(x))` equals `x` (use `equals` for deep equality). Doubles: finite only (no NaN/∞). Durations: `Duration(milliseconds: n)`, `n ≥ 0`. JSON map values: strings, ints, finite doubles, booleans, null, and lists of those, nested at most 2 deep.
- [[specs/orchestrator_v3/notes/utc_date_time_converter|UtcDateTimeConverter]]: `fromJson(toJson(d)) == d` for UTC `DateTime`s built from microseconds since epoch between years 1970 and 2200.
- [[specs/orchestrator_v3/notes/variant_content|VariantContent]]: for each of the four constructors with arbitrary prompts / answers / choices (MCQ `answer` within `choices`' index range), `VariantContent.fromRow(v.type, v.toJson()) == v`.
- [[specs/orchestrator_v3/notes/fsrs_card|FsrsCard]] / `ReviewLog`: build values that satisfy the `FsrsCard` assert (`step == null` exactly when `state == CardState.review`), UTC dates; `X.fromJson(x.toJson()) == x` — encode through `jsonDecode(jsonEncode(...))` to mimic storage.
- Strings come from `fuzzText()`. Each property uses `fuzzProperty` defaults.

## Don't

- Don't change any file under `lib/` — a failing property halts the run for a human.
- Don't generate values the types reject by contract (non-UTC times, NaN).
