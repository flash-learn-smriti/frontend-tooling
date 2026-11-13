---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: term
---
# human chain

Chain 08 changes `docs/`, which no agent may write, so it is run by hand.

1. After chain 07's PR merges: `git switch -c feat-agentctl_amend_spec--08 origin/feat-agentctl_amend_spec`.
2. Per step, in order: `just step-deps TOPIC=agentctl_amend_spec STEP=08-SS` first (it applies the step's `version:` and commits it), then make the changes the step lists and run its `verify:`. Commit with the step's `commit:` subject and the trailers `Agent-Topic: agentctl_amend_spec`, `Agent-Chain: 08`, `Agent-Step: 08-SS` and `Agent-Phase: human`.
3. At the end, all green: `just agentctl-test`, `just lint`, `just format`, `just docs-check` and `just plan-check TOPIC=agentctl_amend_spec`.
4. Push, open a PR into `feat-agentctl_amend_spec` (not draft), merge it with a merge commit, then run `just restack TOPIC=agentctl_amend_spec`.

## Decisions

D15, D16.
