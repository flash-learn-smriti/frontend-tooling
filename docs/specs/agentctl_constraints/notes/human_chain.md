---
tags:
  - spec-note
topic: agentctl_constraints
kind: term
---
# human chain

Chain 03 changes `docs/` and `.claude/`, which no agent may write, so it is run by hand.

1. After chain 02's PR merges: `git switch -c feat-agentctl_constraints--03 origin/feat-agentctl_constraints`.
2. Per step, in order: `just step-deps TOPIC=agentctl_constraints STEP=03-SS` first (it applies the step's `version:` and commits it), then make the changes the step lists and run its `verify:`. Commit with the step's `commit:` subject and the trailers `Agent-Topic: agentctl_constraints`, `Agent-Chain: 03`, `Agent-Step: 03-SS` and `Agent-Phase: human`.
3. At the end, all green: `just agentctl-test`, `just lint`, `just format`, `just docs-check` and `just plan-check TOPIC=agentctl_constraints`.
4. Push, open a PR into `feat-agentctl_constraints` (not draft), merge it with a merge commit, then run `just restack TOPIC=agentctl_constraints`.

## Decisions

D1, D16.
