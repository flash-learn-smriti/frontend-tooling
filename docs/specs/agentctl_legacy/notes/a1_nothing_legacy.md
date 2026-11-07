---
tags:
  - spec-note
topic: agentctl_legacy
kind: behaviour
id: A1
---
# A1 · nothing outside core and the areas

Given the finished feature, when `tool/agentctl/test/structure_test.dart` runs on the real tree,
then `placementIssues`, `importIssues`, `constructionIssues`, `directIoIssues` and
`lineCapIssues` are all empty, and no `.dart` file sits directly in `lib/src/`, under
`lib/src/commands/` or under `lib/src/orchestrator/`.

## Decisions

D2, D11.
