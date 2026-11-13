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

- [[specs/agentctl_unit_tests/notes/a1_given_an_lcov_report_whose_tool|A1 — Given an lcov report whose tool/agentctl/lib]]
- [[specs/agentctl_unit_tests/notes/a2_given_8|A2 — Given 8]]
- [[specs/agentctl_unit_tests/notes/a3_given_a_package_without_the_flutter|A3 — Given a package without the Flutter]]
- [[specs/agentctl_unit_tests/notes/a4_given_a_document_whose_frontmatter_holds|A4 — Given a document whose frontmatter holds]]
- [[specs/agentctl_unit_tests/notes/a5_given_a_chain_that_changed_tool|A5 — Given a chain that changed tool/agentctl]]
- [[specs/agentctl_unit_tests/notes/a6_given_no_coverage_floor|A6 — Given no coverage_floor]]
- [[specs/agentctl_unit_tests/notes/a7_given_a_chain_that_did_not|A7 — Given a chain that did not]]
- [[specs/agentctl_unit_tests/notes/a8_given_a_chain_gate_red_on|A8 — Given a chain gate red on]]
- [[specs/agentctl_unit_tests/notes/a9_given_tool_agentctl_with_8|A9 — Given tool/agentctl with 8]]
- [[specs/agentctl_unit_tests/notes/a10_given_feature_start_topic_self_hosting|A10 — Given feature-start <topic> --self-hosting]]
- [[specs/agentctl_unit_tests/notes/a11_given_this_feature|A11 — Given this feature]]
- [[specs/agentctl_unit_tests/notes/a12_given_the_agent_collaborators_agent_launcher|A12 — Given the agent collaborators (agent launcher]]
- [[specs/agentctl_unit_tests/notes/a13_given_the_phases_and_the_step|A13 — Given the phases and the step]]
- [[specs/agentctl_unit_tests/notes/a14_given_the_gate_collaborators_gate_runner|A14 — Given the gate collaborators (gate runner]]
- [[specs/agentctl_unit_tests/notes/a15_given_the_review_collaborators_review_book|A15 — Given the review collaborators (review book]]
- [[specs/agentctl_unit_tests/notes/a16_given_the_reporting_collaborators_github_reporter|A16 — Given the reporting collaborators (GitHub reporter]]
- [[specs/agentctl_unit_tests/notes/a17_given_the_run_collaborators_run_access|A17 — Given the run collaborators (run access]]
- [[specs/agentctl_unit_tests/notes/a18_given_the_commands_that_hold_logic|A18 — Given the commands that hold logic]]
- [[specs/agentctl_unit_tests/notes/a19_given_a_strict_step_with_goldens|A19 — Given a strict step with goldens]]
- [[specs/agentctl_unit_tests/notes/a20_given_a_gate_that_fails_on|A20 — Given a gate that fails on]]
- [[specs/agentctl_unit_tests/notes/a21_given_a_quality_reviewer_that_reports|A21 — Given a quality reviewer that reports]]
- [[specs/agentctl_unit_tests/notes/a22_given_an_implementer_that_disputes_a|A22 — Given an implementer that disputes a]]
- [[specs/agentctl_unit_tests/notes/a23_given_self_hosting_true_and_a|A23 — Given self_hosting: true and a step]]
- [[specs/agentctl_unit_tests/notes/a24_given_the_finished_feature|A24 — Given the finished feature]]
- [[specs/agentctl_unit_tests/notes/a25_given_a_deletion_step|A25 — Given a deletion step]]
- [[specs/agentctl_unit_tests/notes/a26_given_the_finished_feature_on_the|A26 — Given the finished feature on the]]
- [[specs/agentctl_unit_tests/notes/a27_given_the_finished_feature|A27 — Given the finished feature]]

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

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
