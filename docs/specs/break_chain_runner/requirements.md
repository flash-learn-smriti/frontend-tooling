---
tags:
  - spec
topic: break_chain_runner
status: In progress
created: 2026-10-15
issue: "[#261](https://github.com/Shakleen/smriti-frontend/issues/261)"
estimate_steps: 45
estimate_days: 5
self_hosting: true
planned_steps: 41
planned_days: 5
actual_days: 2.2
steps_per_day_actual: 18.6
---
# Break chain runner

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-15 |
| **Last updated** | 2026-10-18 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.8+2 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#261](https://github.com/Shakleen/smriti-frontend/issues/261) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-break_chain_runner` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature break_chain_runner` |

## Progress

<!-- Maintained by `just progress TOPIC=break_chain_runner` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Entities | Done | 8 | — |
| 02 | Run services | Done | 6 | — |
| 03 | Agents | Done | 5 | — |
| 04 | Phases | Done | 6 | — |
| 05 | Review | Done | 5 | — |
| 06 | Run edges | Done | 4 | — |
| 07 | Composition | Ready for review | 7 | 2026-10-18 |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Splits the `ChainRun` god class (`orchestrator/run_chain.dart`, about 3.8k lines) along
its real responsibilities: a step pipeline that runs a list of `Phase` strategies (red,
green, snap, polish, check), the escalation ladder (`climb`, attempts, arbitration,
diagnosis), the review pipeline (reviewers, skeptic, fix, defer), the gate runner that
the phases call, commit and trailer writing, and GitHub reporting (sync, halt report,
wrap-up). Each collaborator is a class with a narrow interface; adding a phase or role
means a new file plus one registration. Everything lands under `chain/` in the
foundation's layout; `Step`, `Finding`, `ReviewState`, `LadderResult` and run state
become freezed, and collaborators are injected. Every step is `tdd: refactor`: one
collaborator out per step, at most three `lib/` files, and the matching slice of
`run_chain_test.dart` moved to a test file named for the collaborator with its
assertions unchanged. Ends with `run_chain.dart` deleted or under 400 lines and off the
allowlist. Pure refactor; leaves out new behaviour, the gate commands and the test
pyramid.

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. [[specs/break_chain_runner/notes/chain_run|ChainRun]] is split into one class per
   responsibility, each with a narrow constructor; the full list, with the methods each takes
   from `run_chain.dart`, is [[specs/break_chain_runner/notes/collaborators|collaborators]].
2. A step runs through a step pipeline over a list of
   [[specs/break_chain_runner/notes/phase|Phase]] strategies (red, green, snap, polish,
   check); adding a phase is one new file implementing `Phase` plus its
   `@LazySingleton(as: Phase, scope: 'run')` annotation.
3. Everything lands in the `chain` area: entities in `lib/src/chain/domain/`, collaborators
   in `lib/src/chain/presentation/`; `Step` moves to `lib/src/plan/domain/entities/`.
4. `Finding`, `ReviewState`, `LadderResult`, `Step`,
   [[specs/break_chain_runner/notes/run_context|RunContext]] and
   [[specs/break_chain_runner/notes/run_state|RunState]] are freezed; the mutable run state is
   one `RunState` value held by a `RunStateStore`.
5. Every collaborator is registered in the container's `run` scope and resolved from it;
   `entry.dart` registers the per-run values and the hand-built adapters
   ([[specs/break_chain_runner/notes/run_scope|run scope]]).
6. `lib/src/orchestrator/run_chain.dart` is deleted; `ChainRun` lives in
   `lib/src/chain/presentation/chain_run.dart` at 400 lines or fewer; no new file is over
   400 lines and the line-cap allowlist loses its `run_chain.dart` entry.
7. Every test of `run_chain_test.dart` survives with its name and assertions, moved to a
   test file named for the collaborator it mainly exercises
   ([[specs/break_chain_runner/notes/test_slices|test slices]]); the shared harness moves to
   `test/support/chain_run_harness.dart`.
8. Pure refactor: every commit, trailer, ledger row, PR body, halt report and state file the
   run writes is byte for byte what it writes today, and a chain halted by today's code
   resumes under the new code.

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about. The planner derives the rest with
     you, and every step's tests trace back to one of these. Number them A1, A2, ... -->

- **A1** — Given the test case names and the assertion total of `tool/agentctl/test` at a
  step's base, when the step ends, then every name still exists (file and group ignored) and
  the assertion total is not lower — the `check` gate of every `tdd: refactor` step.
- **A2** — Given the finished feature, when `test/structure_test.dart` runs, then
  `lib/src/orchestrator/run_chain.dart` does not exist, `lineCapAllowlist` has no entry for
  it, `lib/src/chain/presentation/chain_run.dart` and every other new file are at or under
  400 lines, and the placement and import rules pass.
- **A3** — Given the existing tests, unchanged in their assertions, when they run against
  the split code, then commit subjects and trailers, ledger rows, PR bodies, halt reports,
  `current.json`, the halt memory and the disputes file are what they are today.
- **A4** — Given a `review-<stage>.json` as today's code writes it, when it is read into a
  `ReviewState` and written back, then the JSON string is identical (keys `posted, complete,
  reviewed, findings`; each finding `id, data, refuted, skeptic, challenged, source,
  deferred, defer_reason, replied`); a file without `challenged` or `complete` reads them as
  `true`, without `reviewed` as `[]`, without `source` or `skeptic` as `''`, without
  `refuted`, `deferred` or `replied` as `false`.
- **A5** — Given the run scope built with the test fakes, when `getAll<Phase>()` is read and
  sorted by `order`, then it yields red, green, snap, polish, check with orders 10, 20, 30,
  40, 50; a `strict` step with goldens runs all five in that order, a `refactor` step skips
  red, a `characterize` step skips green, a step without goldens skips snap.
- **A6** — Given a chain halted mid-step by today's code (trailers, `current.json`, the halt
  memory and a review state on disk), when the split code re-runs it, then it resumes at the
  same unit with the same session decision as today — pinned by the existing resume, halt
  memory and review-resume cases.

## States

Not a UI change. The run's own states are unchanged: preflight, a step's phases, the chain
gate, the bench, the spec and quality reviews, the wrap-up, a halt, an interrupt, a restart
(exit 75), an infrastructure stop (exit 3).

## Breakpoints

None: `tool/agentctl` is a command-line tool.

## Deletions and replaced behaviour

- `lib/src/orchestrator/run_chain.dart` (the `ChainRun` class, `Finding`, `ReviewState`,
  `reviewBatches`, `LadderResult`, `inAnyPackage`, `Log`, the chain-title helpers) — every
  symbol moves; none is deleted outright.
- The `run_chain.dart` entry in `lineCapAllowlist`.
- `ChainRun`'s hand-wired constructor: `entry.dart` and the test harness resolve it from the
  run scope instead.
- `test/run_chain_test.dart`: its groups move to `test/chain/presentation/*_test.dart`; what
  is left (the end-to-end cases) becomes `test/chain/presentation/chain_run_test.dart`.
- No behaviour, string, file format, gate or command changes.

## Non-functional requirements

- ≥ 90 % line coverage on every new or changed lib file (per chain). The chain gate's diff
  coverage doesn't measure agentctl; it holds because every moved line keeps the tests that
  covered it.
- Every new hand-written `lib/` file at or under 400 lines.
- Gate time: each step's `check` stays within `step_gate_minutes` (40).

## Out of scope

- New behaviour of any kind.
- The gate commands (`commands/orchestrator_gates.dart` and the other `commands/`).
- The test pyramid: no new mock-based unit tests per collaborator; the moved end-to-end
  tests stay end-to-end.
- The `GitHub` and `Board` typedefs, shrinking `entry.dart`, the `commonEnv` import cycle
  between `entry.dart` and the chain run.
- Freezing `Plan`, `Chain`, `GateOutcome`, `AgentSpec`, `Role`, `Rung`, `TrailerCommit`.

## Wireframes

None.

## Open questions

None left; settled in the plan's Decisions.

## Decisions

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
