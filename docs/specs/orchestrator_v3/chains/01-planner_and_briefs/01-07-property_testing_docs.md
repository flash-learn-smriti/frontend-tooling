---
id: 01-07
title: property-testing rules in testing, planner, critic and test-writer docs
goal: G2
packages: [tool/agentctl]
tdd: none
runner: human
workspace_red_ok: false
decisions: [D25, D26, D28]
read: [docs/guides/testing.md, docs/guides/planning.md, .claude/skills/plan-feature/SKILL.md, .claude/agents/plan-critic.md, tool/agentctl/prompts/test-writer.md]
verify: ["just docs-check"]
forbid: []
commit: "docs(workflow): property tests and tdd characterize"
---
# 01-07 · Property-testing docs

Part of [[specs/orchestrator_v3/plan|plan]] · goal G2 · API in [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]], mode in [[specs/orchestrator_v3/notes/characterize|characterize]].

## Goal

Planner, critic and test-writer all know when and how to write a property, and what `tdd: characterize` means — before the fuzz chains run.

## Do

- `docs/guides/testing.md`: new section **Property tests** — `fuzz_support` as a dev dependency, `fuzzProperty(description, arbitrary, body)` with the fixed seed and 100 runs (50 for database properties, a fresh in-memory `AppDatabase` per example), name the property for the invariant, prefer round trips / idempotence / bounds / "never throws", pin a found counterexample as an example test, no unseeded `Random()` in tests.
- Same section: generate text with `fuzzText()` (BMP, no lone surrogates) rather than kiri_check's default `string()`, which emits lone surrogates and astral code points that SQLite and substring cuts mangle; cut substrings on rune boundaries; async bodies (database, mocktail) pass `shrink: false`.
- Same section: which layers get properties (domain and data: codecs, converters, mappers, DAOs, repositories' failure mapping, pure scheduling maths) and what is out of scope (UI, platform channels, engine).
- `docs/guides/planning.md`: `tdd` bullet gains `characterize` (tests pinning existing behaviour: pass at red, no stubs, no lib change, no green, a failure halts).
- `.claude/skills/plan-feature/SKILL.md` step-design bullets: every new pure function, mapper, converter or DAO round trip gets ≥ 1 property case; tests that pin existing behaviour use `tdd: characterize`.
- `.claude/agents/plan-critic.md` check 3: a new domain or data function without a property case; a characterize step that declares stubs or changes lib.
- `tool/agentctl/prompts/test-writer.md`: how to write `fuzzProperty` cases (the case name is the `fuzzProperty` description; arbitraries and `fuzzText` from `package:fuzz_support/fuzz_support.dart`); apply the step's `pubspec.yaml` bullets (dev dependency, version) in red; in a characterize step write no stubs, change no `lib/` file, and treat a failing case as a finding — never weaken a generator or assertion to make it pass.

## Don't

- Don't document `test_support` as re-exporting `fuzz_support` — it doesn't (D26).
