---
id: 05-05
title: FSRS, load balancer and capped due count invariants
goal: G10
packages: [flash_card]
tdd: characterize
workspace_red_ok: false
decisions: [D25, D28]
read: [packages/flash_card/AGENTS.md, packages/flash_card/lib/src/scheduler/fsrs_scheduler.dart, packages/flash_card/lib/src/scheduler/fsrs_constants.dart, packages/flash_card/lib/src/scheduler/load_balancer.dart, packages/flash_card/lib/src/database/capped_due_count.dart, packages/flash_card/test/src/scheduler/fsrs_scheduler_test.dart, packages/fuzz_support/AGENTS.md]
tests:
  - file: packages/flash_card/test/src/scheduler/fsrs_property_test.dart
    cases:
      - "any rating sequence keeps stability at or above stabilityMin (A34)"
      - "any rating sequence keeps difficulty within minDifficulty and maxDifficulty (A34)"
      - "retrievability stays within 0 and 1 at any later time (A34)"
      - "the same seed gives the same review results (A34)"
  - file: packages/flash_card/test/src/scheduler/load_balancer_property_test.dart
    cases:
      - "findInterval returns null or a value within lower and upper (A35)"
  - file: packages/flash_card/test/src/database/capped_due_count_property_test.dart
    cases:
      - "cappedDueCount stays within 0 and the available count (A35)"
verify: ["cd packages/flash_card && flutter test --no-pub test/src/scheduler test/src/database/capped_due_count_property_test.dart"]
forbid: ['\bRandom\(\)']
commit: "test(flash_card): scheduler invariant properties"
---
# 05-05 · Scheduler invariants

Part of [[specs/orchestrator_v3/plan|plan]] · goal G10 · a [[specs/orchestrator_v3/notes/characterize|characterize]] step using [[specs/orchestrator_v3/notes/fuzz_support|fuzz_support]].

## Goal

The spaced-repetition maths keeps its bounds for any review history, not just the vectors in the fixtures.

## Do

- An arbitrary review history: a list of 1–30 `(Rating, elapsed)` pairs, `elapsed` 0 minutes to 400 days; apply them in order to `FsrsCard.newCard()` with `reviewCard(card, rating, reviewDateTime: t)`, `t` advancing from a fixed UTC base (as `fsrs_scheduler_test.dart` loads `baseUtc`).
- Every `FsrsScheduler` gets `random: Mulberry32Random(seed)` (the default seeds from the clock).
- After every review: `stability >= stabilityMin`, `minDifficulty <= difficulty <= maxDifficulty` (when non-null); `retrievability(card, at: t + d)` in [0, 1] for an arbitrary `d` from 0 to 100 years (keeps `t + d` inside `DateTime`'s range).
- Determinism: two schedulers built with `Mulberry32Random(seed)` for the same arbitrary `seed` produce equal results for the same history.
- `LoadBalancer(dueCounts: …, easyDays: …, today: …, random: Mulberry32Random(seed))` with `dueCounts` of 1–400 non-negative ints, `easyDays` exactly 7 levels, `0 ≤ lower ≤ upper < dueCounts.length`, `lower ≤ interval ≤ upper` and `interval ≤ maxLoadBalanceInterval`: the result is `null` or within `[lower, upper]` (unconstrained ints make it vacuously `null`, and a negative `lower` throws `RangeError`).
- `cappedDueCount` (import `package:flash_card/src/database/capped_due_count.dart`): arbitrary non-negative ints; result in `[0, newAvailable + reviewAvailable]`.
- No version bump (05-04 bumped flash_card for this chain).

## Don't

- Don't change any file under `lib/`.
- Don't use an unseeded `Random()` — seed `Mulberry32Random` from the generated value.
