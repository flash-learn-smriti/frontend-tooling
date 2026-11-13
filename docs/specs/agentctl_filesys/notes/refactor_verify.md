---
tags:
  - spec-note
topic: agentctl_filesys
kind: rule
---
# Refactor verify

What a `tdd: refactor` step's `verify:` runs, given what the gates already run. Copied from
[[specs/agentctl_repo/notes/refactor_verify|agentctl_repo]] and still true.

## Facts

- Green runs no tests in refactor mode. Check runs the test files the step changed plus every
  test file importing a changed `lib/` file directly (following `export`s), and halts on a
  lost case name or a lower assertion total.
- So `verify:` is `dart analyze --fatal-infos` plus up to five of the smallest test files that
  import the edited files directly; check is the full guard.
- `test/run_chain_test.dart` (about 13 minutes) is never in `verify:`; `step_gate_minutes` is
  40 on `dev`.
- No codegen in `verify:`; the implementer runs `dart run tool/agentctl/bin/agentctl.dart gen tool/agentctl`
  from the repo root itself when it changed an annotation.
- A refactor step may edit tests (setup, imports, a receiver) but no case name may be lost
  and no matcher weakened.

## Decisions

D21.
