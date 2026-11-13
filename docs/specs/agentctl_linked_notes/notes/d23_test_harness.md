---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: decision
id: D23
---
# D23 · Test harness

The new rules are pure functions tested without a temp directory, a git repository or a process: `noteOf`, `planOf(format:)`, `planStep(decisions:, cases:)` and `writeStep` in `test/support/plan_builders.dart` are the shared builders, an in-memory workspace serves where a `Workspace` is needed, and `plan4` in `test/_fixture.dart` is for the wiring step 01-06 alone. Every step that needs no temp directory carries `forbid_tests:` against one. *(planner)*
