---
tags:
  - spec-note
topic: agentctl_repo
kind: rule
---
# Refactor verify

What a `tdd: refactor` step's `verify:` runs, given what the gates already run.

## Facts

- Green runs no tests in refactor mode. Check runs the test files the step changed plus every
  test file importing a changed `lib/` file directly (following `export`s, not `import`s inside
  `lib/`), and halts on a lost case name or a lower assertion total.
- So `verify:` is `dart analyze --fatal-infos` (which compiles every importer, however far) plus
  up to five of the smallest test files that import the edited files directly: a quick signal
  at green. Check is the full guard.
- `test/run_chain_test.dart` takes about 13 minutes on the dev machine (measured while planning)
  and is never in `verify:`. Check runs it whenever a step edits a file it imports directly
  (`run_chain.dart`, `repo.dart`, `github.dart`, `board.dart`, `claude.dart`, `retry.dart`,
  `supervisor.dart`, `shell.dart`, `step_context.dart`, `green.dart`, `orchestrator_gates.dart`,
  …), which is most steps of this feature, so `step_gate_minutes` is 40 (D29).
- No codegen in `verify:`; the implementer runs `agentctl gen tool/agentctl` itself when it
  changed an annotation.

## Decisions

D18.
