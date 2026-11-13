---
id: 01-03
title: plan-check repeated-identifier rule
goal: G1
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D3, D4]
read: [tool/agentctl/lib/src/commands/plan_check.dart, tool/agentctl/lib/src/spec.dart, tool/agentctl/test/workflow_git_test.dart]
stubs: |
  // tool/agentctl/lib/src/commands/plan_check.dart
  List<String> identifierIssues(Workspace ws, Plan plan);
  String snakeCase(String identifier);
tests:
  - file: tool/agentctl/test/workflow_git_test.dart
    cases:
      - "an identifier backticked in three spec files with no linked note fails, naming it and the files (A1)"
      - "an identifier with a note linked from one of its files passes (A2)"
      - "a note that exists but is linked from none of the files still fails (A1)"
      - "an identifier in two files' bodies passes even when step frontmatter repeats it (A3)"
      - "single-hump and dotted identifiers are ignored"
      - "snakeCase maps DeckOptionsModel to deck_options_model and GitHub to git_hub"
      - "a spec without a notes folder is exempt"
verify: ["just agentctl-test", "just plan-check TOPIC=orchestrator_v3"]
forbid: []
commit: "feat(agentctl): plan-check requires notes for repeated identifiers"
---
# 01-03 · Repeated-identifier rule

Part of [[specs/orchestrator_v3/plan|plan]] · goal G1 · the rule is specified in [[specs/orchestrator_v3/notes/linked_notes|linked notes]].

## Goal

A planner can't repeat an entity across three spec files without giving it a note and linking it.

## Do

- `identifierIssues`: files = `requirements.md`, `plan.md` and every step file of the plan; for each, take the body only (step files: `Step.body`; the others: text after a leading frontmatter block).
- Identifiers: exact backtick content matching `^[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+$` (≥ 2 humps; `Failure`, `Foo.bar`, `FORCE` are ignored). Skip fenced code blocks.
- For each identifier found in ≥ 3 files: pass when `docs/specs/<topic>/notes/<snakeCase(id)>.md` exists **and** any of the counted files contains `[[specs/<topic>/notes/<snake>` (alias or heading allowed). Otherwise one issue: `'<plan dir>: `Id` appears in N files (<comma-separated paths>) but no note specs/<topic>/notes/<snake> is linked'`.
- `snakeCase`: split before each capital that follows a lower-case letter or digit, and before the last capital of a capital run followed by a lower-case letter; join with `_`, lower-case.
- Only when `docs/specs/<topic>/notes/` exists: specs written before this rule (`improve_identification`) have no notes folder and stay valid.
- Call it from `planIssues`.
- Run `just plan-check TOPIC=orchestrator_v3`: this plan must pass its own rule (fix the spec, not the rule, if it doesn't).

## Don't

- Don't count `docs/specs/<topic>/notes/*.md` or step frontmatter (`stubs:`, `tests:`).
- Don't make it a warning; plan-check has only errors.
