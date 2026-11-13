---
id: 03-05
title: "Step brief; briefs.dart deleted"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D16, D23]
read: []
files:
  - tool/agentctl/lib/src/agents/domain/step_brief.dart
  - tool/agentctl/lib/src/orchestrator/briefs.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/plan_format2_test.dart test/probe_context_test.dart test/chain/presentation/phases/red_phase_test.dart"
forbid: ['\bprint\(', 'ConfigRepository\(']
commit: "refactor(agentctl): the step brief into agents/domain; briefs.dart deleted"
---
# 03-05 · Step brief; briefs.dart deleted

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/import_only_edits|import-only edits]].

## Goal

The step brief builder lives in `agents/domain/step_brief.dart` and `lib/src/orchestrator/briefs.dart` no longer exists (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/agents/domain/step_brief.dart`: `_frontmatter`, `linkedNotesSection`, `readEntry`, `harnessEntry`, `StepBrief`, `stepContext`, `_hasHarness`, `_withoutHeading`, `plannedCaseChars`, `briefFrameChars`, `briefTokens`, `testWriterBriefTokens`, bodies unchanged. It imports `Budgets` from `chain/domain/entities/budgets.dart` (not the `config.dart` barrel) and no `data/` file.
- Delete `lib/src/orchestrator/briefs.dart`.
- Repoint every remaining importer (the chain-presentation phases, `arbiter.dart`, `probe_context.dart`, `plan_check.dart`, the tests) with import-only edits; `grep -rn "orchestrator/briefs.dart\|'briefs.dart'" tool/agentctl/lib tool/agentctl/test` finds nothing.

## Don't

- Don't change what a brief contains: the inlined list, the order of its sections and the token estimate stay byte for byte.
