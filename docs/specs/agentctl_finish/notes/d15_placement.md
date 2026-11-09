---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D15
---
# D15 · Placement and property tests

Pure functions live in `tool/agentctl/lib/src/plan/domain/`, entities in its `entities/` (freezed), the gate function in `plan/presentation/`, the command in `plan/presentation/commands/`. Property cases are seeded `Random` loops in a plain `test`, as `test/plan/domain/changed_lines_test.dart` does: `fuzz_support` needs Flutter and agentctl runs under `dart test`. Tests are in memory (`MemoryFileStore`, `FakeGitHub`, `CommandHarness`), never `Fixture.create`. *(planner)*
