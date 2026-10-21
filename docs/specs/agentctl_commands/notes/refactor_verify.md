---
tags:
  - spec-note
topic: agentctl_commands
kind: rule
---
# Refactor verify

What a step's `verify:` runs.

## Facts

- Always `dart analyze --fatal-infos` and `test/structure_test.dart` (placement, imports,
  line cap, construction, direct I/O), from `tool/agentctl`.
- Plus the test files that exercise the moved code, named in the step. `check` also runs
  every test file importing a changed `lib/` file directly; the chain gate runs the whole
  agentctl suite under self hosting.
- Every step that adds a command or changes `lib/agentctl.dart` also runs
  `test/agentctl_dispatch_test.dart` and `test/agentctl_gate_output_test.dart` (the CLI pins
  of 01-02 and 01-03). They run the binary in a subprocess, so no import makes `check` pick
  them.
- No codegen in `verify:`: after adding or changing an annotation, run
  `dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root and commit the
  generated part and `lib/src/core/di/injection.config.dart`.

## Decisions

D21, D22
