---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: term
---
# human chain

Both chains change `docs/` (and chain 02 also `.claude/` and `tool/`), which no agent may
write, so they are run by hand, step by step.

1. Chain 01, after `just publish-plan`: `git fetch origin`, then
   `git switch -c feat-agentctl_workflow_doc--01 origin/feat-agentctl_workflow_doc`.
   Chain 02, after chain 01's PR merges: `git fetch origin`, then
   `git switch -c feat-agentctl_workflow_doc--02 origin/feat-agentctl_workflow_doc`.
2. Per step, in order: `just step-deps TOPIC=agentctl_workflow_doc STEP=<CC-SS>` first (it
   applies the step's `version:` and commits it; a step without one is a no-op), then do what
   the step lists and run its `verify:` from the repository root. Commit with the step's
   `commit:` subject and the trailers `Agent-Topic: agentctl_workflow_doc`,
   `Agent-Chain: <CC>`, `Agent-Step: <CC-SS>` and `Agent-Phase: human`.
3. At the end of each chain, all green: `just docs-check`,
   `just plan-check TOPIC=agentctl_workflow_doc`, `just lint` and `just format`. Chain 02 adds
   `just agentctl-test`, because 02-07 touches `tool/agentctl`.
4. Push, open a PR into `feat-agentctl_workflow_doc` (not draft), merge it with a merge commit,
   then run `just restack TOPIC=agentctl_workflow_doc`.

## Decisions

D4, D15, D17, D18.
