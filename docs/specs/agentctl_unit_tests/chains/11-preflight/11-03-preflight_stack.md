---
id: 11-03
title: "Preflight: stacked chains"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/preflight_stack_test.dart
    cases:
      - "chain 02 with chain 01's PR ready switches to feat-topic--02 from origin/feat-topic--01, opens its PR on feat-topic--01 and sets the stack line 'Stacked on chain 01 #1' (A17)"
      - "chain 02 with chain 01's PR a draft throws naming that PR's URL before any switch or PR (A17)"
      - "preflight asks GitHub for the chain PRs once and never for a single PR (A17)"
      - "a started chain behind its base only has its PR retargeted, logs that the next restack merges it, and merges nothing (A17)"
      - "an unstarted chain behind its base merges it with 'Merge <base> into <branch>' (A17)"
      - "a conflicting merge of the base throws 'merging <base> into <branch> conflicts' (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/preflight_stack_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for Preflight's stacked chains"
---
# 11-03 · Preflight: stacked chains

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/preflight_unit|Preflight unit setup]] ·
[[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] · [[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How a chain stacks on the one below it is pinned on Preflight over FakeGitHub (A17).

## Do

- New file using `PreflightUnit(chains: 2, chainNumber: 2)` and `happy()`.
- Chain 01's PR is `FakeGitHub.prs['feat-topic--01']` (number 1, draft or ready); the URL comes
  from it. Count `findPrs` and `findPr` in `FakeGitHub.calls`.
- "Started": `git.out(['log', …, 'origin/feat-topic..<branch>'])` lists a commit with trailers
  `Chain: 02` and a step; behind the base: the merge-base differs from the base's head. Verify
  `repo.merge` (never, once with the message, or throwing for the conflict) — read `restack()`
  (top-level, `lib/src/feature/…` or `lib/src/orchestrator/`) for its calls.
- Every case passes on today's code; `test/stack_test.dart` and `test/restack_test.dart` already
  pin `stackBase` and `restack` themselves.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/preflight_test.dart`:

- "stacked chains chain 02 branches from chain 01's branch and its PR targets it while 01 is ready (A9)" → case 1 (and `test/stack_test.dart` "stackBase stacks on a ready previous chain (A9)")
- "stacked chains chain 02 stops with chain 01's PR URL while 01 is a draft (A10)" → case 2 (and `test/stack_test.dart` "stackBase refuses a draft previous chain with its URL (A10)")
- "preflight asks GitHub for the chain PRs once" → case 3
- "stacked chains a resumed chain gets no merge into its own branch mid-run; its retarget still happens" → case 4 (and `test/restack_test.dart` "a running chain gets no merge, only its retarget")
- cases 5 and 6 pin the merge path the restack case went through (and `test/restack_test.dart` "a human fix pushed to chain 01 is merged into chain 02 (A14)").
