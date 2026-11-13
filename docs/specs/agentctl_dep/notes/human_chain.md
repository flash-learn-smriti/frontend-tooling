---
tags:
  - spec-note
topic: agentctl_dep
kind: term
---
# human chain

Chain 05 changes `docs/`, `.claude/`, the `justfile` and the root and package guides, which no
agent may write, so it is run by hand.

1. After chain 04's PR merges: `git switch -c feat-agentctl_dep--05 origin/feat-agentctl_dep`.
2. Per step, in order: run `dart run tool/agentctl/bin/agentctl.dart step-deps agentctl_dep 05-SS`
   first (it applies the step's `version:` and commits it; 05-02 adds the `just step-deps` recipe),
   then make the changes the step lists and run its `verify:`; commit with the step's `commit:`
   subject and trailers `Agent-Topic: agentctl_dep`, `Agent-Chain: 05`, `Agent-Step: 05-SS`,
   `Agent-Phase: human`.
3. At the end: `just test`, `just lint`, `just format`, `just docs-check` and
   `just plan-check TOPIC=agentctl_dep` all green.
4. Push, open a PR into `feat-agentctl_dep` (not draft), merge it with a merge commit, then
   `just restack TOPIC=agentctl_dep`.
