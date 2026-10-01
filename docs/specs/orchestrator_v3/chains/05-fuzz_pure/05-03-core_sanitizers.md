---
id: 05-03
title: core sanitizers and comparisonKey are idempotent
goal: G9
packages: [core]
tdd: strict
workspace_red_ok: false
decisions: [D28, D29]
read: [packages/core/AGENTS.md, packages/core/lib/src/domain/sanitization/comparison_key.dart, packages/fuzz_support/AGENTS.md, docs/guides/testing.md]
tests:
  - file: packages/core/test/src/domain/sanitization/sanitizer_properties_test.dart
    cases:
      - "TrimSanitizer is idempotent (A36)"
      - "LowerCaseSanitizer is idempotent (A36)"
      - "NameSanitizer is idempotent (A36)"
      - "MultiSanitizer of trim then lower case is idempotent (A36)"
      - "comparisonKey is idempotent (A36)"
      - "comparisonKey strips trailing punctuation mixed with spaces, so a. . becomes a (A51)"
      - "comparisonKey keeps leading punctuation, so -5 stays -5"
verify: ["cd packages/core && flutter test --no-pub test/src/domain/sanitization"]
forbid: []
commit: "fix(core): comparisonKey strips mixed trailing punctuation and spaces"
---
# 05-03 · Idempotent sanitizers

Part of [[specs/orchestrator_v3/plan|plan]] · goal G9 · property helper in [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

Sanitizing twice changes nothing, and two answers differing only in closing punctuation and spaces compare equal.

## Do

- Bump `packages/core/pubspec.yaml` `version:` 1.0.1 → 1.1.0; add `fuzz_support: any` under `dev_dependencies`.
- `comparison_key.dart`: strip trailing sentence punctuation and whitespace to a fixpoint — loop `replaceAll(RegExp(r'[.,;:!?।]+$'), '')` + `trim()` until the string stops changing (a single `[.,;:!?।\s]+$` pass isn't enough: `trim()` strips U+0085, `\s` doesn't). Update the doc comment.
- Properties with `fuzzProperty` over `fuzzText()` plus U+0085 and U+00A0 mixed in: `f(f(s)) == f(s)` for `TrimSanitizer`, `LowerCaseSanitizer`, `NameSanitizer`, `MultiSanitizer(sanitizers: [TrimSanitizer(), LowerCaseSanitizer()])` (via `sanitize`) and `comparisonKey`.
- Example tests for `'a. .'` → `'a'` and `'-5'` → `'-5'`.

## Don't

- Don't strip leading punctuation (`-5` and `5` must stay different).
- Don't add diacritic folding — the `ponytail:` on `comparisonKey` stands.
