---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: component
---
# BudgetGuard

The run collaborator that counts what a unit of work spent: `tool/agentctl/lib/src/chain/presentation/agents/budget_guard.dart`, `BudgetGuard`; tests in `tool/agentctl/test/chain/presentation/agents/budget_guard_test.dart`.

## Facts

- `runs(key)` is the ledger's agent rows of `key`; `spent(key)` sums their tokens and is checked against `phase_tokens` before every launch in `AgentLauncher.runAgent`, which caps the launch's token limit at what is left.
- `LadderAttempt` counts the `budget_exceeded` rows of `runs(key)` against `overruns`, whose halt names `run_tokens`.
- `tooBig(key, step, why)` is the deferrable `step too big: <why>` halt.
- After this feature `runs(key)` starts after the newest `human` commit of the key's step, by its committer time (`TrailerCommit.time`).

## Decisions

D24, D25.
