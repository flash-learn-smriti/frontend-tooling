---
tags:
  - spec-note
topic: orchestrator_v3
kind: component
---
# fuzz_support

`packages/fuzz_support` — the property-testing helper every package's tests use. Scaffolded by hand in step 01-08 (the root `pubspec.yaml` workspace list is protected); `fuzzProperty` is written in step 05-01.

```dart
const int fuzzSeed = 20260930;
const int fuzzRuns = 100;

/// One test named [description]: [body] runs for [runs] values of
/// [arbitrary], generated from [seed]. A failure reports the shrunk
/// counterexample, shrunk for at most [fuzzShrinkTries] attempts.
void fuzzProperty<T>(
  String description,
  Arbitrary<T> arbitrary,
  FutureOr<void> Function(T value) body, {
  int runs = fuzzRuns,
  int seed = fuzzSeed,
  bool shrink = true,   // false for async bodies
});

/// BMP text without lone surrogates: printable ASCII, space, tab,
/// `.,;:!?।`, Latin-1 letters, Bengali (U+0980–U+09FF).
Arbitrary<String> fuzzText({int minLength = 0, int maxLength = 40});
```

- Wraps `kiri_check` 1.3.x: `property(description, () => forAll(arbitrary, body, maxExamples: runs, seed: seed, …))`. The barrel `package:fuzz_support/fuzz_support.dart` also exports `package:kiri_check/kiri_check.dart` (arbitraries: `integer()`, `string()`, `list()`, `combine2()`, …).
- `fuzzProperty` registers **one ordinary test** under `description`: the red gate matches it at runtime, and the check gate's `testDeclarations` finds `fuzzProperty('…')` calls from step 01-04 on.
- Depends only on `flutter_test` and `kiri_check` — no cycle with `core`. `test_support` does **not** re-export it (kiri_check's top-level names would clash in files that import both).
- Packages add `fuzz_support: any` under `dev_dependencies` (`resolution: workspace`).
- Fixed seed, fixed run count: gates never flake. When a property fails, pin the shrunk counterexample as an ordinary example test in the fix step.
- Shrinking is `ShrinkingPolicy.bounded` with `maxShrinkingTries: fuzzShrinkTries` (1000). `ShrinkingPolicy.full` ignores the limit, and a failing property over a wide arbitrary with a slow body shrank for hours; shrinking is synchronous, so the test timeout never fired.
- Database properties use `runs: 50`, `shrink: false` and a fresh in-memory `AppDatabase` per example. kiri_check shrinks by calling the body without awaiting it, so async bodies (database, mocktail) must turn shrinking off; their failure report is the unshrunk example.
- Never use kiri_check's default `string()`: it spans all Unicode categories, lone surrogates and astral code points included, which SQLite stores as U+FFFD and substring cuts split. Use `fuzzText()` and cut on rune boundaries.
- kiri_check always adds edge cases and the first example, so an explicit `runs` below ~10 or an exhaustive arbitrary doesn't run exactly `runs` times.
