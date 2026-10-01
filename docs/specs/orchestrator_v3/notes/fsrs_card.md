---
tags:
  - spec-note
topic: orchestrator_v3
kind: entity
---
# FsrsCard

`packages/flash_card/lib/src/scheduler/fsrs_card.dart`, freezed, exported through `scheduler/scheduler.dart`.

- Fields: `@UtcDateTimeConverter() required DateTime due`, `String? cardId`, `@Default(CardState.learning) CardState state`, `int? step`, `double? stability`, `double? difficulty`, `@UtcDateTimeConverter() DateTime? lastReview`.
- `@Assert('(step == null) == (state == CardState.review)')` — generators must respect it.
- `FsrsCard.fromJson(Map)`, generated `toJson()`, `FsrsCard.newCard({String? cardId, DateTime? due})`.
- Sibling `ReviewLog` (`fsrs_review_log.dart`): `{required Rating rating, @UtcDateTimeConverter() required DateTime reviewDateTime, String? cardId, int? reviewDuration}` with `fromJson`.
- Enums: `Rating` `again(1) hard(2) good(3) easy(4)`; `CardState` `learning(1) review(2) relearning(3)`.
- Dates go through [[specs/orchestrator_v3/notes/utc_date_time_converter|UtcDateTimeConverter]].
