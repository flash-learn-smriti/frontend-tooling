---
id: 02-01
title: "A run's commits carry their committer time"
packages: [tool/agentctl]
tdd: strict
version: 0.85.0
decisions: [D24]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/trailers.dart
  - tool/agentctl/lib/src/workspace/data/repositories/git_repository.dart
stubs: |
  // lib/src/orchestrator/trailers.dart — not a tdd-stub: TrailerCommit
  // gains an optional named `this.time` (`final DateTime? time;`), null
  // when the log had no time field.
tests:
  - file: tool/agentctl/test/workspace/data/repositories/git_repository_history_test.dart
    cases:
      - "parseLog reads a record's fourth field as its time, in UTC (A23)"
      - "parseLog of a record with three fields has no time (A23)"
      - "commitsSince gives each commit its committer time (A23)"
passes_at_red:
  - "parseLog of a record with three fields has no time (A23)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_history_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/workspace/data/repositories/git_repository_history_test.dart test/orchestrator_units_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): a run's commits carry their time"
---
# 02-01 · Commit time

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/trailer_commit|TrailerCommit]] · [[specs/agentctl_amend_spec/notes/budget_guard|BudgetGuard]].

## Goal

The run can tell a human fix commit from the agent runs before it: each commit it reads knows
when it was made (A23).

## Do

- `trailers.dart`: `TrailerCommit` gains the optional `time` of the stubs. `parseLog` reads a
  fourth `\x1f` field, when there is one, with `DateTime.tryParse(…)?.toUtc()`; its comment names
  the optional `%x1f%cI`.
- `git_repository.dart`, `commitsSince`: the format becomes `%H%x1f%s%x1f%B%x1f%cI%x1e`.
- Tests: the `parseLog` cases pass string literals, such as
  `'abc\x1fsubject\x1fbody\x1f2026-10-30T12:00:00+06:00\x1e'`, whose time is
  `DateTime.utc(2026, 10, 30, 6)`. The `commitsSince` case compares against
  `git log -1 --format=%cI` of the same commit.

## Don't

- Don't change the other `--format=%H%x1f%s%x1f%B%x1e` callers (preflight, rollback, plan-check,
  tracking): only the run's commits need a time.
- Don't make `time` required: fifteen call sites build a `TrailerCommit` without one.
