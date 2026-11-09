---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D7
---
# D7 · Recipes

Every `justfile` recipe that takes `TOPIC` (chain, feature-run, restack, gh-sync, publish-plan, progress, status, rollback, …) calls agentctl through the launcher, re-runs on 75 and 3 included. `just plan-check` and `just agentctl-test` keep running the worktree's code on purpose.
