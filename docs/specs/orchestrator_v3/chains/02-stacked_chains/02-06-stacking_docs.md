---
id: 02-06
title: workflow docs for stacking
goal: G4
packages: [tool/agentctl]
tdd: none
runner: human
workspace_red_ok: false
decisions: [D8, D9, D10, D11, D12, D24]
read: [docs/workflow/workflow_resumability.md, docs/workflow/agentic_workflow.md, docs/workflow/workflow_git_and_github.md, docs/workflow/workflow_chain_run.md, docs/workflow/feature_runbook.md, docs/guides/planning.md, tool/agentctl/templates/chain-pr.md]
verify: ["just docs-check"]
forbid: []
commit: "docs(workflow): stacked chain PRs"
---
# 02-06 · Stacking docs

Part of [[specs/orchestrator_v3/plan|plan]] · goal G4 · rules in [[specs/orchestrator_v3/notes/stacking|stacking]].

## Goal

The workflow docs describe the stacked run you'll actually use for chains 05–06.

## Do

- `docs/workflow/agentic_workflow.md`: lifecycle diagram — `just feature-run` loops chains while you review; drop "The next chain won't start until the previous chain PR is merged"; entry-point list gains `feature-run`, `restack`.
- `docs/workflow/workflow_git_and_github.md`: gitGraph with chain 02 branched from chain 01 and merge commits; the "What is created" table (chain branch from the previous chain branch while unmerged; chain PR base); "merge chain PRs with a merge commit, bottom-up"; restack and its halts.
- `docs/workflow/workflow_chain_run.md` Preflight: step 2 becomes ready-or-merged; step 3 becomes restack (merges, fast-forward pushes, conflict halts).
- `docs/workflow/feature_runbook.md` and `docs/guides/planning.md` lifecycle block: `just feature-run TOPIC=` as the normal path, `just chain N=` for one chain, `just restack TOPIC=` after merges; review comments are fixed by hand.
- `docs/workflow/workflow_resumability.md`: restack instead of the rebase flow.
- `docs/workflow/feature_runbook.md`: the "review and squash-merge the chain PR" row becomes "merge with a merge commit, bottom-up"; how to fix a lower chain from a second worktree (`git worktree add ../frontend-wk-<topic>-fix feat-<topic>--NN`) while an upper chain runs.
- `tool/agentctl/templates/chain-pr.md`: a line telling the reviewer to merge with a merge commit, bottom-up.

## Don't

- Don't remove "Parallel chains or features" from `workflow_not_included` — still out of scope.
