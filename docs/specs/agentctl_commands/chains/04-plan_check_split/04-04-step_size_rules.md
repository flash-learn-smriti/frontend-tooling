---
id: 04-04
title: "Step size rules"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D20, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/step_size_rules.dart
  - tool/agentctl/lib/src/commands/plan_check.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/plan_format2_test.dart test/orchestrator_units_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the step size rules into plan/domain"
---
# 04-04 · Step size rules

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

The step size rules and the verify-command parsing live in `plan/domain/step_size_rules.dart`, and `plan_check.dart` is under the cap and off the allowlist (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/plan/domain/step_size_rules.dart`: `maxCases`, `maxFiles`, `maxDoBullets`, `maxExemplarLines`, `maxReadFileChars`, `sizeIssues`, `_agentctlDir`, `_isAgentctlSource`, `_codegen`, `_runsWholeTree`, `_namesNoTestFile`, `_cdInto`, `_flutterTest`, `_dartTest`, `_agentctlSuite`, `_valueOptions`, `runsGoldens`, bodies unchanged. It imports `briefTokens` and `testWriterBriefTokens` from `agents/domain/step_brief.dart` (03-05) and no `data/` file.
- `lib/src/commands/plan_check.dart`: delete them and import the new file (`stepIssues` keeps using `runsGoldens` and `maxExemplarLines`); it ends at about 270 lines.
- `lib/src/core/layout/line_cap.dart`: delete the `'lib/src/commands/plan_check.dart'` entry.
- Repoint any test importing these names (import-only).

## Don't

- Don't change a limit's value or a size message.
