---
id: 05-01
title: fuzzProperty with a fixed seed and run count
goal: G9
packages: [fuzz_support]
tdd: strict
workspace_red_ok: false
decisions: [D26]
read: [packages/fuzz_support/AGENTS.md, packages/fuzz_support/pubspec.yaml, docs/guides/testing.md]
stubs: |
  // packages/fuzz_support/lib/src/fuzz_property.dart (exported from lib/fuzz_support.dart)
  const int fuzzSeed = 20260930;
  const int fuzzRuns = 100;
  void fuzzProperty<T>(
    String description,
    Arbitrary<T> arbitrary,
    FutureOr<void> Function(T value) body, {
    int runs = fuzzRuns,
    int seed = fuzzSeed,
    bool shrink = true,   // false for async bodies: kiri_check shrinks without awaiting
  });
  /// Text safe to store and slice: BMP code points only, no lone surrogates —
  /// printable ASCII, space and tab, `.,;:!?।`, Latin-1 letters and Bengali (U+0980–U+09FF).
  Arbitrary<String> fuzzText({int minLength = 0, int maxLength = 40});
tests:
  - file: packages/fuzz_support/test/fuzz_property_test.dart
    cases:
      - "runs the body exactly 100 times by default (A31)"
      - "generates the same values on two runs with the default seed (A31)"
      - "runs the body exactly the given number of runs"
      - "generates different values for a different seed"
      - "fuzzText never generates a surrogate or a code point above the BMP"
      - "fuzzText stays within its length bounds"
verify: ["cd packages/fuzz_support && flutter test --no-pub"]
forbid: ['\bRandom\(\)']
commit: "feat(fuzz_support): fuzzProperty"
---
# 05-01 · `fuzzProperty`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G9 · API and rules in [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

Every package can write a deterministic property test in one line, and the gates never see a flaky one.

## Do

- Bump `packages/fuzz_support/pubspec.yaml` `version:` 0.1.0 → 0.2.0.
- `lib/src/fuzz_property.dart`: `fuzzProperty` = `property(description, () => forAll(arbitrary, body, maxExamples: runs, seed: seed, …))` from `package:kiri_check/kiri_check.dart`, configured so a passing property calls `body` exactly `runs` times (check `edgeCasePolicy` / `maxTries` in kiri_check's `forAll`).
- Export it from `lib/fuzz_support.dart` next to the existing kiri_check export.
- `shrink: false` → `shrinkingPolicy: ShrinkingPolicy.off`.
- `fuzzText`: build it from an explicit kiri_check `CharacterSet` / code-point arbitrary; never from the default `string()` (all Unicode categories, lone surrogates included).
- Tests: register counting / recording properties with `fuzzProperty` (their own descriptions), then plain `test(...)`s with the planned names assert on what was recorded (tests run in declaration order within the file). Use a wide arbitrary such as `integer(min: 0, max: 1000000)` and `runs: 20` for the explicit-runs case (kiri_check always adds edge cases, so tiny `runs` or exhaustive arbitraries don't count exactly).
- Update `packages/fuzz_support/AGENTS.md` with the public API.

## Don't

- Don't read a seed from the environment or the clock — the seed is a constant.
- Don't re-export `fuzz_support` from `test_support`.
