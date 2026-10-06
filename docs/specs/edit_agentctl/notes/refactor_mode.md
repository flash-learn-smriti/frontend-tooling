---
tags:
  - spec-note
topic: edit_agentctl
kind: term
---
# tdd: refactor

The step mode for moving and splitting code without changing behaviour, in any package. No red
phase and no `tests:`; the implementer may change `lib/` and `test/`, and move or split test files.
The guarantee: every test case name the package had at the step's start still exists at its end,
and the tests the step could have broken pass.

Where it lives: `tddModes` (`tool/agentctl/lib/src/spec.dart`); plan rules in
`commands/plan_check.dart`; case names and file selection in `lib/src/refactor_cases.dart`; the
verdict in `check` (`commands/orchestrator_gates.dart`); phases in `run_chain.dart`.

## Facts

- Snapshot: the multiset of declaration names (`test`, `testWidgets`, `fuzzProperty`, `property`,
  `blocTest`; not `group`) over every `*_test.dart` under the package's `test/`, read with
  `testDeclarations` at the step's base commit (`StepContext.base()`). File and group are ignored.
- A name whose count drops is a **lost case**: check reports it under `lost_cases`, which is
  human-only (`_humanOnlyCheck`), so the run halts. Added names are fine. A drop in the package's
  total `assertionCount` is `weakened_tests`, human-only too: a gutted body keeps its name.
- Tests run at check: the test files the step modified, plus every test file of the package that
  imports (package URI or relative) a lib file the step modified or deleted, following `export`
  directives inside `lib/`. A failing case goes under `failing_cases` and the fixer runs.
- Plan rules: no `tests:`, `stubs:`, `goldens:` or `passes_at_red:`; 1–3 `files:`; the usual size rules.
- The edit hook lets the implementer edit tests when `AGENT_TDD=refactor`; the green gate skips its
  "tests changed since red" check; check skips the red-snapshot drift check.

## Decisions

D16, D17, D18, D19, D20, D21.
