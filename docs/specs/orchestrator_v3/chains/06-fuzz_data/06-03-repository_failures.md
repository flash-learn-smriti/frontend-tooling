---
id: 06-03
title: repositories map any storage failure
goal: G12
packages: [feature_card, feature_deck, feature_note]
tdd: characterize
workspace_red_ok: false
decisions: [D25, D28]
read: [packages/feature_deck/AGENTS.md, packages/feature_card/lib/src/data/repositories/card_repository.dart, packages/feature_deck/lib/src/data/repositories/deck_repository.dart, packages/feature_deck/lib/src/data/repositories/deck_options_repository.dart, packages/feature_note/lib/src/data/repositories/note_repository.dart, packages/core/lib/src/errors/storage_exception.dart, packages/feature_deck/test/data/repositories/deck_repository_test.dart, packages/fuzz_support/AGENTS.md]
tests:
  - file: packages/feature_card/test/data/repositories/card_repository_property_test.dart
    cases:
      - "insertCard and fetchCard map any storage failure to Failure.storage (A39)"
  - file: packages/feature_deck/test/data/repositories/deck_repository_property_test.dart
    cases:
      - "insertDeck maps any storage failure to Failure.storage (A39)"
  - file: packages/feature_deck/test/data/repositories/deck_options_repository_property_test.dart
    cases:
      - "save maps an immutable-default cause to deckOptionsPresetIsDefault and any other cause to Failure.storage (A39)"
      - "delete maps refused, missing and default-missing causes to their failures and any other cause to Failure.storage (A39)"
  - file: packages/feature_note/test/data/repositories/note_repository_property_test.dart
    cases:
      - "insertNote, updateNote, deleteNote and fetchNote map any storage failure to Failure.storage (A39)"
verify: ["cd packages/feature_card && flutter test --no-pub test/data", "cd packages/feature_deck && flutter test --no-pub test/data", "cd packages/feature_note && flutter test --no-pub test/data"]
forbid: []
commit: "test(card,deck,note): repository failure-mapping properties"
---
# 06-03 · Repository failure mapping

Part of [[specs/orchestrator_v3/plan|plan]] · goal G12 · a [[specs/orchestrator_v3/notes/characterize|characterize]] step using [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

Whatever storage failure a DAO reports, the repository hands the UI a `Failure` and never throws.

## Do

- Bump `version:` by a patch in `feature_card`, `feature_deck` and `feature_note` (first chain-06 step touching each); add `fuzz_support: any` to `feature_card` and `feature_note` `dev_dependencies` (`feature_deck` got it in 05-02).
- Arbitrary storage failure: one of `StorageException.readFailure` / `writeFailure` / `deleteFailure` / `encryptionFailure` with an arbitrary message and a cause drawn from a few plain `Exception`s (and the deck-options causes where relevant) — read `storage_exception.dart` for the factory parameters.
- Mock the DAO with mocktail (as the existing repository tests do, including their analytics mock) to return `Left(failure)`; the repository result is `Left(const Failure.storage())` and the call completes without throwing.
- `DeckOptionsRepository.delete`: `PresetDeletionRefusedException`, `PresetNotFoundException`, `DefaultPresetMissingException` causes map as `_mapDeleteFailure` does; any other cause → `Failure.storage()`. Read the expected failures from the code; the property pins them.
- `fetchCard` / `fetchNote`: a `Left` from the DAO → `Left(Failure.storage())` (not `notFound`).
- `save` maps through `_mapImmutableDefaultFailure`: a `DefaultPresetImmutableException` cause → the failure that mapper returns; anything else → `Failure.storage()`.
- Each property uses `fuzzProperty` with `shrink: false` (async mocktail bodies).

## Don't

- Don't change any file under `lib/` — if a mapping is wrong, the halt is the point.
- Don't touch the existing repository tests.
