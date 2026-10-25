---
id: 08-05
title: "GitHubReporter"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/report/github_reporter_test.dart
    cases:
      - "syncGitHub ready for review ticks this chain's done steps in the chain issue and moves that issue's card to In review, never the PR's (A16)"
      - "syncGitHub ready for review with a deferred finding adds agent:ready and agent:deferred and removes agent:running and agent:halted (A16)"
      - "renderBody lists a deferred finding under Deferred findings with its title, file and line and reason, and leaves a fixed one out (A16)"
      - "renderBody says 'Closes #11' for chain issue 11 and carries the stack line (A16)"
      - "with no board syncGitHub still ticks the checklist and deletes needs-sync (A16)"
      - "a failing PR edit is logged, writes needs-sync and does not throw (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/report/github_reporter_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for GitHubReporter"
---
# 08-05 · GitHubReporter

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What the reporter writes to the PR, its labels, the chain issue and the board is pinned over
FakeGitHub and FakeBoard (A16).

## Do

- `github_reporter_test.dart`: GitHubReporter built as in 07-01's
  `github_reporter_extras_test.dart` (copy its setup; a real `Repo` over the copied templates, a
  real `RunSupport`, a real RunRecords); `RunUnit(board: FakeBoard())` for the board cases.
- The store holds `pr`, `chainIssue` (#11) and `stackLine` ("Targets `feat-topic` · feature PR
  #20"); done steps are `u.commit(…, 'done')`; a deferred and a fixed finding are saved through
  `records` at `u.paths.review('01', 'quality')`.
- Labels, bodies and card moves come from `FakeGitHub.events`/`prs` and `FakeBoard.statuses`;
  needs-sync is `u.paths`' file of that name in `u.files`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

- `test/e2e/report/github_reporter_test.dart` "the board wrap-up moves the chain issue to In review, leaves its PR off the board and ticks every step in the issue" → case 1
- `test/e2e/review/finding_fixer_test.dart` "review remediation a finding that cannot be fixed by rung 2 is deferred: its work is discarded, the PR says so, the next finding is processed and the chain finishes" → cases 2, 3 (and 08-02)
- `test/e2e/review/finding_fixer_test.dart` "review remediation a finding that cannot be fixed by rung 2 a reply that cannot be sent does not fail the chain" → case 3 (and 08-02)
- `test/e2e/report/github_reporter_test.dart` "the board the chain PR names the feature PR it rolls up into" → case 4 (and 11-06)
- `test/e2e/report/github_reporter_test.dart` "the board a run without a board makes no board calls" → case 5
- `test/e2e/run/halt_reporter_test.dart` "infrastructure failures display writes that fail never stop the run; the next sync fixes them", "infrastructure failures three failed editPr calls leave the final body right" → cases 5, 6 (and 09-02)
