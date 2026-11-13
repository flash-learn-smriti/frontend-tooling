---
tags:
  - spec-note
topic: agentctl_legacy
kind: rule
---
# Refactor verify

What a `tool/agentctl` step's `verify:` runs, from `tool/agentctl`.

## Facts

- Always `dart analyze --fatal-infos`, then `dart test` with `test/structure_test.dart` and the
  test files the step names: the moved tests at their new paths, and the tests that call what
  changed.
- A step that changes `lib/agentctl.dart`, `lib/src/core/cli/` or a command also runs
  `test/agentctl_dispatch_test.dart` and `test/agentctl_gate_output_test.dart` (A11). They run
  the binary in a subprocess, so no import makes `check` pick them.
- A step that changes `lib/agentctl.dart`, `orchestrator/entry.dart` (later `core/di/chain_run_root.dart`) or
  `commands/probe_context.dart`, imports included, also runs `test/import_order_test.dart`: no
  lint orders those imports, and the test reads the files by path. Every move runs it.
- `check` runs every test importing a changed `lib/` file on its own; the chain gate runs the
  whole agentctl suite under self hosting.
- No codegen in `verify:` ([[specs/agentctl_legacy/notes/move_rules|move rules]]).

## Decisions

D21.
