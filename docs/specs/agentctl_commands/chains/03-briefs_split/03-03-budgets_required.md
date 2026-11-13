---
id: 03-03
title: "Briefs take budgets from the caller"
packages: [tool/agentctl]
tdd: refactor
decisions: [D18, D23]
read: []
files:
  - tool/agentctl/lib/src/orchestrator/briefs.dart
  - tool/agentctl/lib/src/commands/probe_context.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/plan_format2_test.dart test/probe_context_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): briefs take their budgets from the caller"
---
# 03-03 · Briefs take budgets from the caller

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`stepContext` no longer constructs `ConfigRepository`: a caller without budgets reads them itself, from the same file the fallback read (A1).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/orchestrator/briefs.dart`: `stepContext`, `briefTokens` and `testWriterBriefTokens` take `required Budgets budgets`; `lessonsFor`'s `max:` is `budgets.lessonsMax`; delete the `ConfigRepository` fallback and the `config_repository.dart` import.
- `lib/src/commands/probe_context.dart`: its `stepContext(…)` call passes `budgets: ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files).budgets().orThrow()`, which is what the fallback read.
- Update `stepContext`'s doc comment where it says the budgets default to `config.yaml`'s: they are now the caller's.
- Callers that already pass non-null budgets compile unchanged: the chain-presentation phases and `arbiter.dart` (`RunContext.budgets`), and `plan_check.dart`'s `sizeIssues` (it gets `budgets ?? config.budgets().orThrow()` from `planIssues`).
- Tests calling `stepContext(`, `briefTokens(` or `testWriterBriefTokens(` without `budgets:` pass `budgets: ConfigRepository(ws.abs('tool/agentctl/config.yaml'), files: ws.files).budgets().orThrow()` for their workspace `ws`, so each reads what it read before.

## Don't

- Don't change `plan_check.dart`, the phases or any brief's text.
