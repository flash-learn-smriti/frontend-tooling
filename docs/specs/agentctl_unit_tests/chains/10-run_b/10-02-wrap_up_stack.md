---
id: 10-02
title: "WrapUp: the stack and the actuals"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16, D21]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/wrap_up_stack_test.dart
    cases:
      - "while another chain's PR is a draft, wrap-up leaves the feature PR a draft and the feature card where it is (A16)"
      - "when every other chain is ready, wrap-up marks the feature PR ready and moves the feature card to In review (A16)"
      - "on the last chain with a start commit 60 hours earlier and 25 planned steps, requirements.md gets actual_days 2.5 and steps_per_day_actual 10.0 and the feature issue one drift comment (A16)"
      - "without a start commit no actuals are written and the issue gets no comment (A16)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/wrap_up_stack_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the wrap-up's stack and actuals"
---
# 10-02 · WrapUp: the stack and the actuals

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How the last chain's wrap-up finishes the feature PR, the card and the actuals is pinned on
WrapUp over FakeGitHub and FakeBoard (A16).

## Do

- New file beside 10-01's, same construction, with `RunUnit(board: FakeBoard())` and a two-chain
  plan (`planOf` of two chains) at chain 2 for the last-chain cases.
- `FakeGitHub.prs` holds the feature PR (#20, a draft, base `dev`) and chain 01's PR (draft or
  ready); the feature issue is #7 in requirements.md (`**GitHub issue** | [#7](…)`, as this
  spec's table writes it) with `planned_steps: 25` in its frontmatter.
- The start commit is found through `repo.gitRepository.out(['log', '--all', …])`: stub it with
  `'<iso time>\x1f…Agent-Topic: topic\nAgent-Phase: start\x1e'` (read `featureStartedAt` for the
  exact format); `u.clock` is 60 hours later.
- `everyChainReady`, `finishStack` and `commentDrift` are top-level and run over the fakes.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/report/github_reporter_test.dart`:

- "the board wrap-up leaves the card In progress while another chain is not ready (A29)", "the board wrap-up leaves the feature PR a draft while another chain is not ready" → case 1
- "the board the last chain's wrap-up moves the card to In review (A29)", "the board the last chain's wrap-up marks the feature PR ready, the bottom of the stack" → case 2 (and `test/feature_run_test.dart` "the feature PR, the bottom of the stack turns ready once every chain is ready or merged")
- "the board actuals the In-review wrap-up writes actual_days and steps_per_day_actual and comments on the feature issue (A45)" → case 3 (and `test/estimates_test.dart` actualsFor and driftReport cases)
- "the board actuals without a start commit the wrap-up writes no actuals" → case 4
