---
title: TDD modes
aliases:
  - tdd modes
  - tdd
  - tdd mode
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_phases]]"
  - "[[workflow_gates]]"
  - "[[workflow_enforcement]]"
---
# TDD modes

A step's `tdd:` field picks one of five modes. The mode decides which [[workflow_phases|phases]] the step has, who may edit tests, and which failures halt the run. [[planning#Step files]] says when to pick each mode and what `plan-check` requires of it; this note says what the run does.

## strict

Runs [[workflow_phases#red|red]], then [[workflow_phases#green|green]], and the rest. The `test-writer` writes the planned tests and stubs in red, and every case must fail for the right reason ([[workflow_gates#red]]). The `implementer` then makes them pass and edits no test: a test it believes wrong is a dispute for the arbiter ([[workflow_disputes#Test disputes]]), and a [[workflow_phases#red-fix|red-fix]] changes it. A test changed since red fails [[workflow_gates#check]]. A failed gate halts only after the ladder is spent.

## behaviour

The phases and edit rules of `strict`. The tests pin behaviour only; pixels are pinned by the step's `goldens:`, which the `test-writer` writes in red as scenarios and [[workflow_phases#snap|snap]] renders after green. A golden failure always halts ([[workflow_gates#snap]]).

## none

No red and no stubs. Runs [[workflow_phases#green|green]] and the rest. The `implementer` may delete test files that only covered deleted code and never edit one. `red` returns a pass without running anything.

## characterize

Runs [[workflow_phases#red|red]] and skips green. The `test-writer` writes tests for behaviour the code already has, and every case must already pass. Red judges neither the reason for a failure nor passing cases, and it fails a step that changes a `lib/` file. A failing case is a found bug, which halts the run: the plan needs a fix step for it. Integration files are covered the same way: they run alone on a virtual display ([[workflow_enforcement#Device tests]]). `plan-check` rejects `stubs:` on a `characterize` step but does not check that `files:` is empty; the red gate is what rejects a changed `lib/` file.

## refactor

No red. Runs [[workflow_phases#green|green]] and the rest. The `implementer` may edit, move and split tests as the step says, which the edit hook allows only in this mode. The guarantee is a promise about names and assertions: `every test case name the package had` at the step's start must still exist at its end, and the package's total assertion count must not drop. The gate for that is [[workflow_gates#check]], which instead of the tests-changed-since-red check judges `lost_cases`, `weakened_tests` and `failing_cases`. Names and assertions are counted over both `test/` and `integration_test/`, but only `test/` files run there. The test files the step could have broken run there. A lost case or a weakened test halts without a fixer; a failing case goes to the `fixer`. `plan-check` rejects `tests:`, `stubs:`, `goldens:` and `passes_at_red:` on a refactor step.

## In the code

- `tddModes` (`plan/domain/spec.dart`) lists the five values; `plan/domain/step_rules.dart` holds the per-mode plan rules.
- `hasRed` (`chain/presentation/run/run_access.dart`) skips red for `none` and `refactor`; `GreenPhase.appliesTo` skips green for `characterize`; the implementer brief per mode is in `green_phase.dart`.
- The `AGENT_TDD` environment value read by `hooks/pre_edit.sh` lets the implementer edit tests when it is `refactor`.
- `refactor_verdict.dart` builds the check verdict for `refactor`; the red gate (`gates/presentation/red_gate.dart`) holds the `none` and `characterize` rules.

## Why

- Moving code should not need a red phase, and renaming or dropping a case is how a move hides a lost test, so the name and assertion check replaces the freeze. See [[specs/edit_agentctl/notes/refactor_mode|the refactor mode design note]] (history).
