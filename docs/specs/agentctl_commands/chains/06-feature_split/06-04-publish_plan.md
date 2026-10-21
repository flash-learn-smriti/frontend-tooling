---
id: 06-04
title: "Publish plan"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D20, D23]
read: []
files:
  - tool/agentctl/lib/src/feature/presentation/publish_plan.dart
  - tool/agentctl/lib/src/orchestrator/feature.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/publish_plan_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): publish-plan into feature/presentation"
---
# 06-04 · Publish plan

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`publishPlan` lives in `feature/presentation/publish_plan.dart`, and `feature.dart` is under the cap and off the allowlist (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/feature/presentation/publish_plan.dart`: `publishPlan`, body unchanged (its `configFiles` and `clock` are already required: 04-02). It imports `plan/domain/plan_rules.dart` for `planIssues` and `chain_issue.dart` for `createChainIssue`.
- `lib/src/orchestrator/feature.dart`: delete it and any import only it used; it ends at about 385 lines.
- `lib/src/core/layout/line_cap.dart`: delete the `'lib/src/orchestrator/feature.dart'` entry.
- Repoint `lib/agentctl.dart` and `test/publish_plan_test.dart` — import-only.

## Don't

- Don't change the frontmatter it writes (`planned_steps`, `planned_days`), the PR body or the board updates.
