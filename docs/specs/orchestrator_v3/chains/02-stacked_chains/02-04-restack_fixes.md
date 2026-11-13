---
id: 02-04
title: restack carries hand fixes up; preflight restacks instead of rebasing
goal: G4
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D9, D10, D12]
read: [tool/agentctl/lib/src/orchestrator/run_chain.dart, tool/agentctl/test/run_chain_test.dart]
tests:
  - file: tool/agentctl/test/restack_test.dart
    cases:
      - "a human fix pushed to chain 01 is merged into chain 02 (A14)"
      - "a conflicting human fix aborts the merge, pushes nothing and stops (A14)"
  - file: tool/agentctl/test/run_chain_test.dart
    cases:
      - "preflight restacks before branching and never force-pushes (A14)"
      - "a resumed chain gets no merge into its own branch mid-run; its retarget still happens"
      - "a restack that changes agentctl asks for a restart first"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): preflight restacks instead of rebasing"
---
# 02-04 · Hand fixes and preflight wiring

Part of [[specs/orchestrator_v3/plan|plan]] · goal G4 · rules in [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

A fix you push to a lower chain while upper chains run reaches them at the next chain boundary, and preflight no longer rebases or force-pushes.

## Do

- `restack` (from 02-03): for an unmerged lower chain whose `origin/feat-<t>--NN` is not an ancestor of the upper branch, check out the upper branch, `Repo.merge('origin/feat-<t>--NN', message: 'chore(<t>): restack chain NN+1 on chain NN')`, push without force.
- `MergeOutcome.conflict` → `GateError('restack: merging chain NN into chain NN+1 conflicts — resolve by hand with an Agent-Phase: human commit, then re-run')`; the merge is already aborted and nothing is pushed.
- [[specs/orchestrator_v3/notes/chain_run|ChainRun]] `preflight()`: call `restack(ws, topic, plan, github)` after `repo.fetch()` and before the chain branch is created or switched to; delete the `isAncestor(baseRef, 'HEAD')` → `git rebase` block and the `rebased` flag; `repo.push(branch)` without `force`.
- `restack` gains `{String? running}`: the branch of a chain that has already started (has step commits or an `InProgress` record, or a dirty tree) receives **no merges** — a merge mid-step would land lower-chain lines in the step's diff (check scope, `forbid:`, coverage). Its PR retarget still happens (safe: the merged lower commits are already its ancestors). Pending merges into it happen at the next `just restack` or chain boundary. Preflight passes `running` when resuming.
- `rollback` (`feature.dart`) refuses to roll back a chain while a higher chain branch of the topic exists.
- When the chain branch already exists and `baseRef` is not an ancestor of it (restack just moved the base), merge `baseRef` into it with `Repo.merge` instead of rebasing.
- Keep the agentctl-changed check (`_agentctlCode()` before/after) so a restack that changes agentctl still returns `ChainRun.restartCode`; rename the existing test "a rebase that changes agentctl asks for a restart first" to the case above and make it go through restack.
- `feature.dart` `rollback` keeps its own force push — out of scope here.

## Don't

- Don't resolve conflicts automatically, and never let an agent do it.
- Don't act on PR review comments (D12).
