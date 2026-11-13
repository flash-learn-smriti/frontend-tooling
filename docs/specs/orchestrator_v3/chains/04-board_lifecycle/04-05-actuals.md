---
id: 04-05
title: actuals and drift report
goal: G8
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D22, D23]
read: [tool/agentctl/lib/src/orchestrator/run_chain.dart, tool/agentctl/lib/src/orchestrator/repo.dart, tool/agentctl/lib/src/git.dart]
stubs: |
  // tool/agentctl/lib/src/estimates.dart
  class Actuals {
    const Actuals({required this.days, required this.stepsPerDay});
    final double days;          // rounded to 0.1
    final double stepsPerDay;   // rounded to 0.1
  }
  Actuals actualsFor({required DateTime start, required DateTime end, required int plannedSteps});
  String driftReport({int? estimateSteps, int? estimateDays, required int plannedSteps, required int plannedDays, required Actuals actual});
  Future<DateTime?> featureStartedAt(Repo repo, String topic);   // earliest Agent-Phase: start commit of the topic
tests:
  - file: tool/agentctl/test/estimates_test.dart
    cases:
      - "10-01 09:00 to 10-03 21:00 over 23 steps is 2.5 days at 9.2 steps per day (A45)"
      - "the drift report says 0.5 days ahead of plan and shows scope drift in steps (A45)"
      - "the drift report omits the estimate columns when the feature had no milestone estimate"
      - "the start is the earliest Agent-Phase start commit of the topic"
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "the In-review wrap-up writes actual_days and steps_per_day_actual and comments on the feature issue (A45)"
      - "without a start commit the wrap-up writes no actuals"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): measure a feature's actual pace"
---
# 04-05 · Actuals

Part of [[specs/orchestrator_v3/plan|plan]] · goal G8 · formulas in [[specs/orchestrator_v3/notes/estimates|estimates]].

## Goal

When a feature reaches In review, you learn how long it really took against the plan and the milestone estimate, and the numbers are kept for the next estimate.

## Do

- `actualsFor`: hours between start and end ÷ 24, rounded to one decimal; `stepsPerDay` = `plannedSteps / days` rounded to one decimal (days 0 → treat as 0.1).
- `driftReport`: a markdown table — rows Estimate (milestone), Plan, Actual; columns steps, days; then `Speed: 0.5 days ahead of plan` (or `behind`) and `Scope: +N steps vs. the milestone estimate` when an estimate exists.
- `featureStartedAt`: `git log --all --format=%cI%x09%B` filtered to commits carrying `Agent-Topic: <topic>` and `Agent-Phase: start` (use the trailer parser in `trailers.dart`); earliest committer date.
- [[specs/orchestrator_v3/notes/chain_run|ChainRun]] `wrapUp()`: when `last` (computed at the start of `wrapUp()`, 04-04), before the wrap-up commit: read `planned_steps` / `planned_days` / `estimate_*` from requirements frontmatter; start null → skip; else `setFrontmatterValue` `actual_days` and `steps_per_day_actual` (part of the wrap-up commit) and after the push `github.commentIssue(featureIssue, driftReport(...))`.
- Add `commentIssue(int number, String body)` to [[specs/orchestrator_v3/notes/git_hub|GitHub]] (`gh issue comment N --body-file @INPUT`) and [[specs/orchestrator_v3/notes/fake_git_hub|FakeGitHub]].
- Use the injected `now` for `end`; fixture commits get dates via `GIT_COMMITTER_DATE`.

## Don't

- Don't use `ChainRun._started` or `DateTime.now()` for the measurement.
