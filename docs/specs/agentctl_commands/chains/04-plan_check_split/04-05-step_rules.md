---
id: 04-05
title: "Step rules"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/step_rules.dart
  - tool/agentctl/lib/src/commands/plan_check.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan_format2_test.dart test/orchestrator_units_test.dart test/workflow_git_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the step field rules into plan/domain"
---
# 04-05 · Step rules

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

The step frontmatter and body rules live in `plan/domain/step_rules.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/plan/domain/step_rules.dart`: `_commitSubject`, `stepIssues`, `_exemplarIssues`, bodies unchanged, importing `step_size_rules.dart` (`runsGoldens`, `maxExemplarLines`), `spec_text.dart` and legacy files only.
- `lib/src/commands/plan_check.dart`: delete them and import the new file; what remains is `planIssues`, `runnerIssues`, `planConfig` and `planCheck`.
- Repoint any test importing these names (import-only).

## Don't

- Don't change a rule's message or the order issues are reported in.
