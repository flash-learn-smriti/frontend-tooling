---
id: 06-01
title: search and browse DAOs never throw and find substrings
goal: G11
packages: [flash_card]
tdd: characterize
workspace_red_ok: false
decisions: [D25, D26, D28]
read: [packages/flash_card/AGENTS.md, packages/flash_card/lib/src/database/daos/search_dao.dart, packages/flash_card/lib/src/database/daos/browse_dao.dart, packages/flash_card/test/src/database/daos/search_dao_test.dart, packages/fuzz_support/AGENTS.md]
tests:
  - file: packages/flash_card/test/src/database/daos/search_dao_property_test.dart
    cases:
      - "search returns a Right for any query without a NUL character (A37)"
      - "search finds a card by any literal substring of at least 3 characters of its title (A37)"
  - file: packages/flash_card/test/src/database/daos/browse_dao_property_test.dart
    cases:
      - "fetch returns a Right for any text, fuzzy or not (A37)"
verify: ["cd packages/flash_card && flutter test --no-pub test/src/database/daos"]
forbid: []
commit: "test(flash_card): search and browse properties"
---
# 06-01 · Search and browse properties

Part of [[specs/orchestrator_v3/plan|plan]] · goal G11 · a [[specs/orchestrator_v3/notes/characterize|characterize]] step using [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

No text a student types can break search or browse, and search always finds what is literally in a title.

## Do

- Bump `packages/flash_card/pubspec.yaml` `version:` by a patch (first step of chain 06 touching flash_card).
- Database per example: open `AppDatabase.forTesting(DatabaseConnection(NativeDatabase.memory()), const Logger(level: LevelEnum.off))` inside the property body and close it at the end; `runs: 50`, `shrink: false` (async body).
- Insert a deck and a card the way `search_dao_test.dart`'s `insertDeck` / `insertCard` helpers do (copy them into the new file; test files don't share helpers here).
- Query arbitrary: `fuzzText()` extended with quotes, `%`, `_`, `*`, `-`, `(`, FTS keywords (`AND`, `OR`, `NOT`, `NEAR`) and Bengali letters; both below and above 3 characters (the LIKE and MATCH paths). `search(query: q, entityType: 'card', limit: 50)` is a `Right`.
- Substring property: arbitrary title from `fuzzText(minLength: 3)` (at least one non-space); pick an arbitrary substring of ≥ 3 runes, cut on rune boundaries; `search(query: sub, entityType: 'card', limit: 50)` returns a hit whose `entityId` is the card's id.
- Browse: `fetch(entityType: 'card', query: (text: q, fuzzy: f, deckIds: const [], …), limit: 20, offset: 0)` — `BrowseQuery` is a record typedef with 11 required fields and no defaults: write the full record literal (empty lists, `false`, nulls) as `browse_dao_test.dart` does is a `Right` for arbitrary `q` and `f`.

## Don't

- Don't change any file under `lib/` — a failure halts for a human.
- Don't reuse one database across examples.
