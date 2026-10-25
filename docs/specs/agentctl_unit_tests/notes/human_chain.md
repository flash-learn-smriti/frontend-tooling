---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: term
---
# human chain

Chains 02 and 13 change the test tree wholesale (a move, then whole-file deletions), the
`justfile` and `docs/`, which no agent step can do: an agent `tdd: none` step must list a `lib/`
file and may only delete test files, and `tdd: refactor` needs one. You run them by hand.

## Per chain

1. After the previous chain's PR merges into `feat-agentctl_unit_tests`:
   `git switch -c feat-agentctl_unit_tests--NN origin/feat-agentctl_unit_tests`.
2. Per step, in order: `just step-deps TOPIC=agentctl_unit_tests STEP=<CC-SS>` first (it writes
   the step's `version:` and commits it), then make the changes the step lists, run its
   `verify:`, and commit with the step's `commit:` subject and the trailers
   `Agent-Topic: agentctl_unit_tests`, `Agent-Chain: NN`, `Agent-Step: <CC-SS>`,
   `Agent-Phase: human`.
3. At the end: `just agentctl-test` (the whole suite — allowed by hand), `just lint`,
   `just format`, `just docs-check` and `just plan-check TOPIC=agentctl_unit_tests` all green.
4. Push, open a PR into `feat-agentctl_unit_tests` (not draft), merge it with a merge commit,
   then `just restack TOPIC=agentctl_unit_tests`.

## Every chain PR (A11)

This feature's chains run on the orchestrator at the merge-base with `dev`, which has no
[[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]] check. Before merging any
chain PR, check out its branch and run `just agentctl-coverage` (added in 02-02; on chain 01's
PR, `dart run tool/agentctl/bin/agentctl.dart coverage tool/agentctl`);
the line coverage must be at least 88.2 % (88.7 − 0.5). Note the value in the PR. A drop below
is a finding on that PR: add the missing unit cases by hand before merging.
