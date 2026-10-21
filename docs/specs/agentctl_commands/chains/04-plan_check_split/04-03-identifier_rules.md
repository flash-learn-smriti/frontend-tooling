---
id: 04-03
title: "Identifier rules"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/identifier_rules.dart
  - tool/agentctl/lib/src/commands/plan_check.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/workflow_git_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the identifier rule into plan/domain"
---
# 04-03 · Identifier rules

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

The repeated-identifier rule lives in `plan/domain/identifier_rules.dart` (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/plan/domain/identifier_rules.dart`: `_fencedBlock`, `_backticked`, `_identifier`, `_leadingFrontmatter`, `identifierIssues`, `snakeCase`, bodies unchanged.
- `lib/src/commands/plan_check.dart`: delete them and import the new file.
- Repoint `test/workflow_git_test.dart` (`identifierIssues`, `snakeCase`) — import-only.

## Don't

- Don't change the rule's thresholds or messages.
