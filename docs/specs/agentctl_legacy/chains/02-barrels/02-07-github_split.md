---
id: 02-07
title: "runGh into gh_command; workflowLabels into github/domain"
packages: [tool/agentctl]
tdd: refactor
decisions: [D15, D18]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/github.dart
  - tool/agentctl/lib/src/github/data/datasources/gh_command.dart
  - tool/agentctl/lib/src/github/domain/workflow_labels.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/github_cli_test.dart test/github/data/datasources/gh_command_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): runGh beside ghCommand, workflowLabels into github/domain"
---
# 02-07 · runGh into gh_command; workflowLabels into github/domain

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/move_rules|move rules]] · [[specs/agentctl_legacy/notes/placement_map|placement map]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]] · [[specs/agentctl_legacy/notes/git_hub|GitHub]] · [[specs/agentctl_legacy/notes/git_hub_repository_interface|GitHubRepositoryInterface]] · [[specs/agentctl_legacy/notes/board_repository_interface|BoardRepositoryInterface]].

## Goal

`orchestrator/github.dart` holds only the typedef and its entities export, so 04-03 can delete it; `runGh` sits beside `ghCommand` and `workflowLabels` in `github/domain` (D18).

## Do

- Move `runGh` (body and doc comment unchanged) to the end of `lib/src/github/data/datasources/gh_command.dart`, with the imports it needs.
- Move `const workflowLabels` (unchanged) into the new `lib/src/github/domain/workflow_labels.dart`.
- `github_reporter.dart`, `publish_plan.dart` and `test/github_cli_test.dart` import the new homes, imports only.
- `orchestrator/github.dart` keeps the `GitHub` typedef and the `github_entities.dart` export, and drops the imports it no longer needs.

## Don't

- Don't delete the typedef yet (04-03).
- Don't change a label's colour or description.
