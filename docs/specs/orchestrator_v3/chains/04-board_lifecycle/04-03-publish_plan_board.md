---
id: 04-03
title: publish-plan sets Ready, milestone, chain order and planned estimate
goal: G7
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D13, D16, D20, D22]
read: [tool/agentctl/lib/src/orchestrator/feature.dart, tool/agentctl/test/run_chain_test.dart]
stubs: |
  // tool/agentctl/lib/src/orchestrator/feature.dart — new named parameters
  Future<GateResult> publishPlan(Workspace ws, String topic, GitHub gh, Say say, {Board? board, AgentctlConfig? config});
tests:
  - file: tool/agentctl/test/publish_plan_test.dart
    cases:
      - "publish-plan moves the card to Ready (A27)"
      - "the feature PR and every chain sub-issue carry the feature's milestone (A27)"
      - "without a milestone nothing gets a milestone (A26)"
      - "chain sub-issue 02 is blocked by 01 and 03 by 02 (A41)"
      - "a second publish-plan adds no duplicate blocked-by links (A41)"
      - "writes planned_steps 23 and planned_days 3 and sets the board Estimate to 3 (A44)"
      - "planned_steps counts only agent steps"
      - "a board missing Draft stops publish-plan before any GitHub event (A23)"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): publish-plan updates the board and milestone"
---
# 04-03 · `publish-plan` on the board

Part of [[specs/orchestrator_v3/plan|plan]] · goal G7 · rules in [[specs/orchestrator_v3/notes/board|Board]], [[specs/orchestrator_v3/notes/estimates|estimates]] and [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

Publishing a plan marks the feature Ready, ties its PR and chain issues to the milestone, mirrors chain order on GitHub, and re-estimates from the real step count.

## Do

- First, right after plan-check: `board?.ensureReady()` — before the commit and any GitHub call (A23).
- Before the plan commit: `planned_steps` = step files whose `runner` is `agent` (human chains have no measured actuals), `planned_days` = `daysFor(steps, config.stepsPerDay)`; `setFrontmatterValue` both into requirements.md so the plan commit carries them.
- After chain issues exist: for NN ≥ 02, `addBlockedBy(issue(NN), issue(NN-1))` unless already present.
- Feature milestone = `gh.issue(featureIssue).milestone`; when set, `setMilestone` on each chain sub-issue and the feature PR (skip ones already on it).
- Board (when given): `setStatus(feature, ready)` and `setFields(estimate: planned_days, target: start + planned_days - 1)` where start = `board.startDate(feature)` or, when null, today (and then also write `start: today`).
- `lib/agentctl.dart` passes board and config.
- Tests: a git fixture with origin on `feat-topic` (reuse the `chainFixture()` helper — move it to `_fixture.dart` if needed), a plan of 23 tiny steps across 3 chains for the A44 case, `FakeGitHub`, [[specs/orchestrator_v3/notes/board|FakeBoard]].

## Don't

- Don't read the chain order back from the "blocked by" links anywhere (D13).
