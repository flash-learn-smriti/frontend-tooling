---
id: 11-06
title: "Preflight: GitHub and the board"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_github_test.dart
    cases:
      - "with chain issue 11, preflight links the PR on feat-topic with 'Closes #11' and moves card 11 to In progress, with no card for the PR and no milestone (A16)"
      - "a found chain PR whose base is the default branch is retargeted to the feature branch (A16)"
      - "a feature PR into dev makes the stack line 'Targets `feat-topic` · feature PR #20' (A16)"
      - "the feature issue 7 named in requirements.md gets its card moved to In progress (A16)"
      - "a board whose check fails stops preflight with a GateError before any GitHub call or branch switch (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/preflight_github_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Preflight's GitHub and board writes"
---
# 11-06 · Preflight: GitHub and the board

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/preflight_unit|Preflight unit setup]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

What Preflight tells GitHub and the board when a chain starts is pinned over FakeGitHub and
FakeBoard (A16).

## Do

- New file using `PreflightUnit(board: FakeBoard())` and `happy()`.
- The chain issue is #11 in `FakeGitHub.issuesByTitle` under the chain's title (read
  `chain_issue.dart` for the title, or seed it as the end-to-end case did); the feature PR is
  `FakeGitHub.prs['feat-topic']` (#20, base `dev`).
- Card moves are `FakeBoard.statuses`; milestones are `setMilestone` in `FakeGitHub.events`
  (none expected).
- The failing board is FakeBoard with `Draft` removed from `options`; "before any GitHub call
  or branch switch": `FakeGitHub.calls` is empty and `git.branch()` never ran.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/report/github_reporter_test.dart`:

- "the board preflight links the chain PR to its issue and moves the issue's card to In progress, leaving the PR off the board" → case 1 (and `test/tracking_test.dart` "linkPr appends the closing keyword a body lacks", "linkPr leaves the PR on [base] when given")
- "the board preflight leaves the chain PR out of the feature's milestone (A28)" → case 1
- "the board preflight moves a PR stranded on the default branch back to its base" → case 2
- "the board the chain PR names the feature PR it rolls up into" → case 3 (and 08-05)
- "the board preflight moves the card to In progress (A28)" → case 4
- "the board a board missing Draft stops preflight before any GitHub write (A23)" → case 5 (and `test/board_test.dart` "ensureReady fails naming every missing Status option before any write (A23)")
