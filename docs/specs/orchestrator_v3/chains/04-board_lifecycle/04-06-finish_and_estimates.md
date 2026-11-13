---
id: 04-06
title: feature-finish Done and agentctl estimates
goal: G8
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D16, D23]
read: [tool/agentctl/lib/src/orchestrator/feature.dart, tool/agentctl/lib/agentctl.dart, justfile]
stubs: |
  // tool/agentctl/lib/src/orchestrator/lifecycle.dart
  Future<void> finishOnBoard(Board? board, int issue);     // → Done
  // tool/agentctl/lib/src/estimates.dart
  GateResult estimates(Workspace ws, {required int configured});   // data: {median, finished, recommended}
tests:
  - file: tool/agentctl/test/lifecycle_test.dart
    cases:
      - "finishOnBoard moves the card to Done (A30)"
  - file: tool/agentctl/test/estimates_test.dart
    cases:
      - "estimates reports the median of two finished features and keeps the configured 10 (A46)"
      - "estimates recommends the median once three features are finished (A46)"
      - "estimates ignores specs without steps_per_day_actual"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): Done on finish; estimates calibration"
---
# 04-06 · Done, and calibration

Part of [[specs/orchestrator_v3/plan|plan]] · goal G8 · rules in [[specs/orchestrator_v3/notes/board|Board]] and [[specs/orchestrator_v3/notes/estimates|estimates]].

## Goal

A shipped feature lands in Done, and the milestone planner can ask how fast features really go.

## Do

- `finishOnBoard`: `ensureReady()` then `setStatus(issue, done)`.
- `featureFinish`: `board?.ensureReady()` before its first GitHub write; after closing the feature issue (with `YES`), `finishOnBoard(board, feature)`; add the `board` named parameter; `lib/agentctl.dart` passes it.
- `estimates`: scan `docs/specs/*/requirements.md` frontmatter for `steps_per_day_actual`; median over those found; `recommended` = median when ≥ 3 else `configured`; summary like `2 finished features, median 8.7 steps/day — keep 10 until 3 are finished`.
- `lib/agentctl.dart` `case 'estimates'` (reads `AgentctlConfig.load(ws)?.stepsPerDay ?? 10`); `usage`; `justfile` `estimates` recipe.

## Don't

- Don't write the recommendation back into `config.yaml` — you decide.
