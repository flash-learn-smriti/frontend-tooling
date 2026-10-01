---
id: 05-02
title: learning-steps codec moves to domain and round-trips
goal: G9
packages: [feature_deck]
tdd: strict
workspace_red_ok: false
decisions: [D27, D28]
read: [packages/feature_deck/AGENTS.md, packages/feature_deck/lib/src/presentation/bloc/deck_options_bloc/inputs.dart, packages/feature_deck/test/presentation/bloc/deck_options_bloc/inputs_test.dart, packages/fuzz_support/AGENTS.md, docs/guides/testing.md]
stubs: |
  // packages/feature_deck/lib/src/domain/codecs/learning_steps_codec.dart
  List<Duration>? parseSteps(String raw);
  String formatSteps(List<Duration> steps);
tests:
  - file: packages/feature_deck/test/domain/codecs/learning_steps_codec_test.dart
    cases:
      - "formatSteps then parseSteps returns any list of positive whole-millisecond durations (A32)"
      - "formats 500 ms as 0.5s (A32)"
      - "formats 1500 ms as 1.5s (A32)"
      - "formats 1234 ms as 1.234s"
      - "formats whole days, hours, minutes and seconds with their unit"
verify: ["cd packages/feature_deck && flutter test --no-pub test/domain test/presentation/bloc/deck_options_bloc"]
forbid: ['toStringAsFixed\(', 'toStringAsPrecision\(']
commit: "fix(deck): learning steps round-trip through the domain codec"
---
# 05-02 · Learning-steps codec

Part of [[specs/orchestrator_v3/plan|plan]] · goal G9 · property helper in [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

Learning steps like `0.5s` survive being shown and saved again, and the parser lives in the domain layer where it belongs.

## Do

- Bump `packages/feature_deck/pubspec.yaml` `version:` 0.53.1 → 0.54.0; add `fuzz_support: any` under `dev_dependencies`.
- Create `lib/src/domain/codecs/learning_steps_codec.dart` holding `parseSteps`, `formatSteps` and their private helpers (`_stepPattern`, `_parseStep`, `_formatStep`) with their doc comments, moved from `presentation/bloc/deck_options_bloc/inputs.dart`; delete them there and import the codec in `inputs.dart` and `bloc.dart` (`load_handlers.dart` and `states.dart` are `part of` files — imports go in their library). Export the codec from `presentation/bloc/deck_options_bloc/barrel.dart` so `deck_options_view_test.dart` keeps seeing `formatSteps` through the barrel.
- `_formatStep`: whole days / hours / minutes as today; else when `ms % 1000 == 0` → `'<s>s'`; else decimal seconds by integer arithmetic: `'${ms ~/ 1000}.${(ms % 1000).toString().padLeft(3, '0')}'` with trailing zeros removed, then `s`.
- Update the `formatSteps` doc comment: it is the exact inverse of `parseSteps` for positive whole-millisecond durations.
- Tests: move the `parseSteps` and `formatSteps` groups from `test/presentation/bloc/deck_options_bloc/inputs_test.dart` into the new test file unchanged, and add the planned cases; the property uses `fuzzProperty` over lists of 1–10 `Duration(milliseconds: n)` with `1 ≤ n ≤ 365 days`.

## Don't

- Don't format through `double` (`/ 1000`, `toStringAsFixed`) — it loses exactness.
- Don't export the codec from the package barrel (the bloc barrel only); don't change the inputs' validators' behaviour.
