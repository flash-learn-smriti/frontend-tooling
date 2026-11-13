---
id: 03-05
title: "Lessons"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/agents/lessons_test.dart
    cases:
      - "appendLessons with no dispute, no pass at rung 3 or higher and no confirmed finding returns '' and launches no scribe (A12)"
      - "an entry for an unknown audience is recorded as lesson_dropped naming it, and a known one is appended and returned (A12)"
      - "a lessons file over the cap is merged by wrapup/lessons-merge before any file is written (A12)"
      - "a pass at rung 3 puts '<key> needed rung 3: <last failure>' in the scribe's brief (A12)"
      - "an entry with an unknown tag is written as [general] (A12)"
      - "capLessons keeps the document when the merge returns no fewer entries (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/agents/lessons_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Lessons"
---
# 03-05 · Lessons

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What the wrap-up learns and where it writes it is pinned on Lessons (A12).

## Do

- `test/chain/presentation/agents/lessons_test.dart`: Lessons
  (`lib/src/chain/presentation/agents/lessons.dart`, constructor :21) from a `RunUnit`'s `ctx`,
  `store`, `ws`, `ledger`; `repo` a real `Repo(u.ws, git: MockGitRepositoryInterface(), read:
  (_) => <the lesson template text>)` (its constructor does no I/O); `agents` a
  MockAgentLauncher (`runFixed` returns the scribe's or the merger's outcome); `records` a
  `MockRunRecords` (`disputes`, `reviewState`); `support` a MockRunSupport (`date`).
- The rung-3 case records a passing gate row at rung 3 with a `lastFailure` on `u.ledger` and
  captures the scribe's brief from `runFixed`.
- The merge case seeds `docs/lessons/planner.md` over the cap and asserts inside the merge stub
  that no lessons file has changed yet.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/agents/lessons_test.dart`:

- "lessons nothing to learn launches no scribe" → case 1
- "lessons an entry for an unknown audience is dropped on the ledger, not silently" → case 2
- "lessons a merge agent runs before any lessons file is written" → case 3
