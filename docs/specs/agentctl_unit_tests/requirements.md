---
tags:
  - spec
topic: agentctl_unit_tests
status: In progress
created: 2026-10-23
issue: "[#264](https://github.com/Shakleen/smriti-frontend/issues/264)"
estimate_steps: 67
estimate_days: 4
self_hosting: true
coverage_floor: 88.7
planned_steps: 59
planned_days: 6
---
# Agentctl unit tests

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-23 |
| **Last updated** | 2026-10-25 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.9+0 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#264](https://github.com/Shakleen/smriti-frontend/issues/264) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_unit_tests` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_unit_tests` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_unit_tests` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Coverage gate | Done | 6 | — |
| 02 | Make room | Done | 2 | — |
| 03 | Agents a | Done | 5 | — |
| 04 | Agents b | Done | 5 | — |
| 05 | Phases | Done | 6 | — |
| 06 | Gates | Done | 6 | — |
| 07 | Review a | Done | 5 | — |
| 08 | Review b | Done | 5 | — |
| 09 | Run a | Done | 7 | — |
| 10 | Run b | Done | 4 | — |
| 11 | Preflight | Done | 6 | — |
| 12 | Commands smoke | Ready for review | 4 | 2026-10-25 |
| 13 | Cleanup | Pending | 6 | — |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

The agentctl suite takes about 6 minutes (872 tests, almost all end to end through
`ChainRun`) and every self-hosted chain pays that at each chain gate. With the seams
from the refactor in place, adds unit tests per collaborator (phases, ladder, review
pipeline, gate runner, reporting, commands) on the shared fakes, then cuts the
end-to-end layer down to a few smoke tests per flow (happy path, halt and resume,
review fix). The first chain adds a line-coverage report for `tool/agentctl/lib` to the
agentctl gate (lcov from `dart test --coverage`) and records the value at the feature's
start in the spec; the chain gate fails if it drops below that. Under the trust rule
that gate code runs only from the next feature on, so inside this feature the number
is in each chain PR for the human to compare, and the floor is enforced by the
orchestrator from `linked_plan_notes` onward. Every end-to-end case
removed is named in the step that removes it next to the unit case that now pins the
same behaviour (`tdd: none` for the deletions, `tdd: characterize` for the unit tests).
Target: the full suite under 60 seconds on the dev machine. Leaves out the Flutter
app's tests.

**Measured while planning** (2026-10-23, `tool/agentctl` 0.80.0, 12-core dev machine): 1,459
tests; `dart test` alone takes 2 min 24 s wall time, 3 min 14 s with `--coverage-path`; the
"about 6 minutes" is the whole `chain-gate`. About 210 cases in 26 files under
`test/chain/presentation/` drive a real git repository through `chainFixture()` and account for
about 600 of the 757 summed test-seconds; `preflight_test.dart` alone takes 61 s. Line coverage
of the hand-written `tool/agentctl/lib` is 88.78 % (8,901 of 10,026 lines), recorded as
`coverage_floor: 88.7`. The unit tests pin behaviour the code already has, so they are
`tdd: characterize`, not `strict` (D2). See [[specs/agentctl_unit_tests/plan|plan]].

## Functional requirements

1. The chain gate measures the [[specs/agentctl_unit_tests/notes/line_coverage|line coverage]]
   of the hand-written `tool/agentctl/lib` whenever it runs the agentctl suite, and reports it.
2. A spec's `coverage_floor:` sets a [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]];
   the chain gate fails when the measured coverage is more than 0.5 points below it.
3. `agentctl coverage <package-dir>` (and `just agentctl-coverage`) prints a package's line coverage.
4. `feature-start … SELF_HOSTING=1` measures the floor and writes it into the new requirements.md.
5. A pure-Dart package under `packages/` gets an lcov report in the chain gate, so diff coverage
   counts it.
6. Every collaborator of the chain run has solitary unit tests on the
   [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]]: phases, step pipeline, ladder,
   ladder attempt, arbiter, agent launcher, budget guard, lessons, gate runner, chain gate, gate
   override, review book, review diffs, skeptic, review poster, finding fixer, review pipeline,
   GitHub reporter, run access, run support, dependencies, committer, run records, halt reporter,
   wrap-up, chain run, preflight; plus the commands that hold logic (run-chain, progress,
   chain-gate, publish-milestone, dev-env, estimates).
7. The [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]] is `test/e2e/`: five smoke
   flows, one file each; no other test drives a chain run, apart from the two named in Out of scope.
8. Every end-to-end case deleted is named in the step that deletes it next to its
   [[specs/agentctl_unit_tests/notes/unit_replacement|replacement]].
9. The agentctl suite runs in under 60 seconds.

## Acceptance examples

- **A1** — Given an lcov report whose `tool/agentctl/lib` files have 8 of 10 executable lines hit,
  a generated `lib/src/x.g.dart` with 0 of 5 and a `test/` file with 0 of 3, when the line
  coverage of `tool/agentctl` is computed, then it is 8 hit of 10 executable, with `SF:` paths
  absolute (`/home/…/tool/agentctl/lib/a.dart`) or package-relative (`lib/a.dart`) counted alike.
- **A2** — Given 8,901 of 10,026 lines hit, when the percentage is taken, then it is 88.7
  (rounded down to one decimal); with no executable line it is 100.0.
- **A3** — Given a package without the Flutter SDK, when the chain gate tests it with coverage,
  then it runs `dart test --reporter json --coverage-path=coverage/lcov.info` in that package and
  that `coverage/lcov.info` feeds diff coverage; a Flutter package still runs
  `flutter test --no-pub --reporter json --coverage`.
- **A4** — Given a document whose frontmatter holds `coverage_floor: 88.7`, when the number is read,
  then it is 88.7; an absent key, a quoted value, a word, or a key only in the body reads as none.
- **A5** — Given a chain that changed `tool/agentctl` and a floor of 88.7, when the agentctl suite
  passes at 88.3 %, then the check `agentctl_coverage` passes and the green summary ends
  `agentctl coverage 88.3% (floor 88.7%)`; at 88.1 % the gate fails with `failed: agentctl_coverage`
  and its data's `agentctl_coverage` reads `88.1% (881/1000 lines), floor 88.7%`.
- **A6** — Given no `coverage_floor`, when the agentctl suite passes, then its coverage is reported
  in the summary (`agentctl coverage 88.3%`) and the data and never fails the gate.
- **A7** — Given a chain that did not change `tool/agentctl`, the gate runs no agentctl suite and
  reports no agentctl coverage; given an agentctl suite cached from an earlier pass, the gate
  reports the coverage stored with it, and re-runs the suite when no lcov was stored.
- **A8** — Given a chain gate red on `agentctl_coverage`, when the fixer is briefed, then the brief
  says tool/agentctl's line coverage fell below its floor, to add unit tests for the code the
  chain added or left untested, and never to lower `coverage_floor`.
- **A9** — Given `tool/agentctl` with 8,901 of 10,026 lines hit, when `agentctl coverage
  tool/agentctl` runs, then it reports ok with summary
  `tool/agentctl line coverage 88.7% (8901/10026 lines)`; when a test fails it reports not ok,
  naming how many failed, with no percentage.
- **A10** — Given `feature-start <topic> --self-hosting`, when the worktree is ready, then
  `tool/agentctl` was tested with coverage there, the new requirements.md carries
  `coverage_floor: <percent>` beside `self_hosting: true`, and it is committed and pushed as
  `docs(<topic>): agentctl coverage floor`; a failing suite stops feature-start with the failure
  and writes no floor; without `--self-hosting` there is no coverage run and no key.
- **A11** — Given this feature, whose own chains run the trusted root without the new gate code,
  when each chain PR is reviewed, then the human runs `just agentctl-coverage` on the chain branch
  and compares it with 88.7 − 0.5 ([[specs/agentctl_unit_tests/notes/human_chain|human chain]]).
- **A12** — Given the agent collaborators (agent launcher, budget guard, lessons, ladder, ladder
  attempt, arbiter), when their unit tests run, then every behaviour the end-to-end cases of
  `test/e2e/agents/` pinned is asserted directly on the class (return value, thrown `Halt`, ledger
  rows, launches, briefs) with no git repository, temporary directory or subprocess.
- **A13** — Given the phases and the step pipeline (deps, red, green, snap, polish, check), when
  their unit tests run, then every behaviour `test/e2e/phases/` pinned is asserted on the phase
  over mocked ladder, committer and gate runner, the same way.
- **A14** — Given the gate collaborators (gate runner, chain gate, gate override), when their unit
  tests run, then every behaviour `test/e2e/gates/` pinned is asserted on the class, the same way.
- **A15** — Given the review collaborators (review book, review diffs, skeptic, review poster,
  finding fixer, review pipeline), when their unit tests run, then every behaviour
  `test/e2e/review/` pinned is asserted on the class, the same way.
- **A16** — Given the reporting collaborators (GitHub reporter, halt reporter, wrap-up), when their
  unit tests run, then every behaviour `test/e2e/report/` and the reporting cases of
  `test/e2e/run/` pinned is asserted on the class over FakeGitHub and FakeBoard.
- **A17** — Given the run collaborators (run access, run support, dependencies, committer, run
  records, chain run, preflight), when their unit tests run, then every behaviour the remaining
  cases of `test/e2e/run/` and `test/e2e/chain_run_test.dart` pinned is asserted on the class.
- **A18** — Given the commands that hold logic, when they are dispatched in-process with their
  dependencies registered as fakes, then: `run-chain topic x` exits 2 with `"x" is not a chain
  number`; `run-chain` with `--override` and no `--reason` exits 2 with
  `run-chain: missing --reason=<value>`; `chain-gate` with no `--base` exits 2 with
  `chain-gate: missing --base=<value>`; `progress topic x` exits 2; `publish-milestone` with no
  board config exits 2 naming `tool/agentctl/config.yaml`; `dev-env` writes `.env.dev` from
  `.env.example`, leaves an existing one alone and fails without an example; `estimates` uses
  10 steps a day without a board config and the board's `steps_per_day` with one.
- **A19** — Given a strict step with goldens, when the chain runs end to end, then it commits red,
  green, snap, polish and the step's done commit in that order, passes the chain gate and both
  reviews with no finding, and the wrap-up marks the PR ready.
- **A20** — Given a gate that fails on every rung, when the chain runs, then it halts with a report
  and `agent:halted`; after a human commit with `Agent-Phase: human`, the re-run runs that gate
  first and finishes the chain.
- **A21** — Given a quality reviewer that reports one finding the skeptic confirms, when the chain
  runs, then the finding is posted, one fixer run fixes it in a `review-fix` commit, the chain gate
  runs again, and the PR is ready.
- **A22** — Given an implementer that disputes a test and an arbiter that rules `test_wrong`, when
  the chain runs, then a `red-fix` commit comes before green and the chain finishes.
- **A23** — Given `self_hosting: true` and a step on `tool/agentctl`, when the chain runs, then the
  step goes red, green, polish and check and commits its `tool/agentctl` files.
- **A24** — Given the finished feature, when `test/test_layers_test.dart` runs, then no test file
  outside `test/e2e/` calls `chainRun(` apart from `test/agentctl_codegen_test.dart` and
  `test/trusted_root_test.dart`, and `test/e2e/` declares exactly five test cases.
- **A25** — Given a deletion step, when it is reviewed, then every end-to-end case it deletes has
  a row naming its replacement — a unit case (step and name), an existing test (file and name)
  or a smoke case — and no deleted case lacks one.
- **A26** — Given the finished feature on the 12-core dev machine, when `dart test` runs alone in
  `tool/agentctl` without coverage, then it takes under 60 seconds of wall time.
- **A27** — Given the finished feature, when `just agentctl-coverage` runs, then the line coverage
  is at least 88.2 % (the floor 88.7 minus 0.5).

## States

- **No floor** (a spec without `coverage_floor`, every feature before this one): coverage is
  reported, never enforced (A6).
- **Cached agentctl suite**: the stored lcov is reported; none stored re-runs the suite (A7).
- **Agentctl untouched by the chain**: no suite, no agentctl coverage (A7).
- **Failing suite**: the test failure is what the gate reports; coverage is not judged on a red
  suite (A5, A9, A10).

## Breakpoints

None: no UI.

## Deletions and replaced behaviour

- The 26 chain-run files under `tool/agentctl/test/chain/presentation/` move to `test/e2e/` (chain
  02) and are deleted whole in chain 13, each case listed with its replacement (A25).
  `deps_applier_test.dart`, `step_deps_test.dart` and `gate_argv_test.dart` stay where they are.
- The `ponytail:` in `flutter_tests.dart` ("no coverage for a package without the Flutter SDK")
  goes (A3).
- The chain gate's agentctl suite always runs with coverage, about 35 % slower per run until the
  suite itself is fast.
- "About nine minutes" in `workspace_gate.dart` and "about 9 minutes" in `docs/guides/planning.md`
  are corrected.

## Non-functional requirements

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- Unit test files create no git repository, temporary directory or subprocess (`forbid_tests:`).
- The end-to-end layer is a count budget, held by `test/test_layers_test.dart` (A24); the wall
  time (A26) is measured by hand at the end.
- Measured 2026-10-25 (A26): `dart test` median wall time 34.4 s over three runs, under 60 s.
- Measured 2026-10-25 (A27): tool/agentctl line coverage 88.7 % (8963/10101), at least 88.2 %.

## Out of scope

- The chain runs inside `test/trusted_root_test.dart` and `test/agentctl_codegen_test.dart`, and
  the slower flat files (`check_gate_test`, `workflow_git_test`, `orchestrator_units_test`).
- Commands whose logic is out of reach without a lib change: `status`, `restack`, `feature-run`,
  `feature-start`, `feature-finish`, `rollback`, and the gate commands' report names.
- Any `lib/` change in the unit chains but 06-04's one sentence in the chain gate fixer's brief
  (D25); a bug a characterize case finds halts the chain and is planned separately.
- The Flutter app's tests and its coverage.
- Enforcing the floor inside this feature (the trust rule; A11).

## Wireframes

<!-- Put images in this spec's assets/ folder and embed them: ![[specs/agentctl_unit_tests/assets/mobile.png]].
     Sketch with Excalidraw ("Create new drawing and embed into active document"); it lands in
     assets/ with an SVG export beside it. Flows and state machines: a mermaid block instead. -->

## Open questions

<!-- Anything you already know is undecided. The planner will grill you on the rest. -->

## Decisions

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
