---
id: 06-02
title: card and note DAO round trips
goal: G11
packages: [flash_card]
tdd: characterize
workspace_red_ok: false
decisions: [D25, D26, D28]
read: [packages/flash_card/AGENTS.md, packages/flash_card/lib/src/database/daos/card_dao.dart, packages/flash_card/lib/src/database/daos/note_dao.dart, packages/flash_card/test/src/database/daos/card_dao_test.dart, packages/flash_card/test/src/database/daos/note_dao_test.dart, packages/fuzz_support/AGENTS.md]
tests:
  - file: packages/flash_card/test/src/database/daos/card_dao_property_test.dart
    cases:
      - "insertCard then fetchCard and fetchVariants return what was inserted (A38)"
  - file: packages/flash_card/test/src/database/daos/note_dao_property_test.dart
    cases:
      - "insertNote then fetchNote returns what was inserted (A38)"
verify: ["cd packages/flash_card && flutter test --no-pub test/src/database/daos"]
forbid: []
commit: "test(flash_card): card and note DAO round-trip properties"
---
# 06-02 · DAO round trips

Part of [[specs/orchestrator_v3/plan|plan]] · goal G11 · a [[specs/orchestrator_v3/notes/characterize|characterize]] step using [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

What a student saves is what they get back, for any valid card or note.

## Do

- Database per example as in 06-01 (`runs: 50`, `shrink: false`); insert a deck first; strings from `fuzzText()`.
- Card: arbitrary title (nullable), tags, a JSON-able `promptTemplate` map, and 0–4 `VariantRow`s with `id: null` and arbitrary `VariantContent`; `insertCard(...)` is a `Right`; read the single card id back as `card_dao_test.dart` does; `fetchCard(id)` returns the title, tags and prompt template; `fetchVariants(...)` returns the variants' `(content, tags)` pairs — compare with `unorderedEquals` (it orders by `createdAt, id`; one batch shares `createdAt` and ULIDs are random within a millisecond, as `card_dao_test.dart` already accounts for).
- Note: arbitrary title, JSON-able content map, tags; `insertNote(...)`; read the id back; `fetchNote(id)` returns them.
- "Valid" = what the DAO documents it accepts: read `card_dao.dart` / `note_dao.dart` first; if the DAO normalizes something (trims, dedupes, sorts tags), generate values already in that form rather than asserting a transformation.
- No version bump (06-01 bumped flash_card).

## Don't

- Don't change any file under `lib/`.
- Don't compare generated ids or timestamps.
