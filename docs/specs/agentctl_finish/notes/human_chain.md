---
tags:
  - spec-note
topic: agentctl_finish
kind: term
---
# human chain

Chain 02 changes `justfile` and `docs/`, which no agent may write, so it is run by hand.

1. After chain 01's PR merges: `git fetch origin`, then `git switch -c feat-agentctl_finish--02 origin/feat-agentctl_finish`.
2. Per step, in order: `just step-deps TOPIC=agentctl_finish STEP=02-SS` first (it applies the step's `version:` and commits it), then do what the step lists and run its `verify:`. Commit with the step's `commit:` subject and the trailers `Agent-Topic: agentctl_finish`, `Agent-Chain: 02`, `Agent-Step: 02-SS` and `Agent-Phase: human`; the migration steps commit once per spec.
3. At the end, all green: `just agentctl-test`, `just lint`, `just format`, `just docs-check` and `just plan-check TOPIC=agentctl_finish`.
4. Push, open a PR into `feat-agentctl_finish` (not draft), merge it with a merge commit, then run `just restack TOPIC=agentctl_finish`.

## Decisions

D4, D5, D14.
