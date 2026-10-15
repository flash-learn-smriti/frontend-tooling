---
tags:
  - spec-note
topic: agentctl_filesys
kind: term
---
# RunConfig

`typedef RunConfig = ({AgentctlConfig? board, Budgets budgets, LadderConfig ladder})` in
`tool/agentctl/lib/src/orchestrator/entry.dart`, built by `loadRunConfig`.

## Facts

- After 05-07 `loadRunConfig(ws, root)` builds it from one
  [[specs/agentctl_filesys/notes/config_repository|ConfigRepository]] on the trusted root's
  config path, each section folded with `orThrow()`; the record type doesn't change.

## Decisions

D16.
