---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D18
---
# D18 · Required parameters

Defaults that would make a moved file import another area's `data/` become required: `readAllowRemoved(files:)` (02-02), `check(configFiles:)` (02-03), `stepContext`/`briefTokens`/`testWriterBriefTokens(budgets:)` (03-03), `planCheck(configFiles:)` and `planIssues(config:)` (04-01, 04-06), `publishPlan(configFiles:, clock:)` (04-02), `sandboxLayout(control:)`, `writeSettings(files:)` (05-04), `loadRunConfig(configFiles:)` (05-06). Every caller passes what the default gave. *(planner)*
