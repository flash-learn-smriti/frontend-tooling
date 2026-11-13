---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: term
---
# human chain

Chain 03 changes `docs/_templates/`, `docs/guides/planning.md` and `.claude/`, which no agent
may write, so it is run by hand.

1. After chain 02's PR merges:
   `git switch -c feat-agentctl_linked_notes--03 origin/feat-agentctl_linked_notes`.
2. Per step, in order: `just step-deps TOPIC=agentctl_linked_notes STEP=03-SS` first (it applies
   the step's `version:` and commits it), then make the changes the step lists and run its
   `verify:`; commit with the step's `commit:` subject and the trailers
   `Agent-Topic: agentctl_linked_notes`, `Agent-Chain: 03`, `Agent-Step: 03-SS`,
   `Agent-Phase: human`.
3. At the end: `just agentctl-test`, `just lint`, `just format`, `just docs-check` and
   `just plan-check TOPIC=agentctl_linked_notes` all green.
4. Push, open a PR into `feat-agentctl_linked_notes` (not draft), merge it with a merge commit,
   then `just restack TOPIC=agentctl_linked_notes`.

## Decisions

D16, D17.
