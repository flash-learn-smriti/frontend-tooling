---
id: 01-08
title: The review note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D8, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F skeptic_batch docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_review.md'
  - 'test "$(grep -l -F review_max_rung docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_review.md'
  - 'grep -q "\[\[workflow_review" docs/workflow/agentic_workflow.md'
  - '! grep -F "**Stage 1, spec compliance" docs/workflow/workflow_chain_run.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for the chain-end review"
---
# 01-08 · Review

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_review.md` says how a chain is reviewed after its chain gate: the
stages, the skeptic, the fixes and what is deferred.

## Do

- Create `docs/workflow/workflow_review.md` in the concept-note shape, with `## Stages`,
  `## Spec compliance`, `## Code quality`, `## Skeptic`, `## Fixes`, `## Deferral` and
  `## Re-runs`. Name `skeptic_batch` and `review_max_rung` by key. Link roles and models to
  `workflow_roles_and_models` headings and the quick gate to `[[workflow_gates#quick]]`.
- Move in items 2–5 and the review part of the flowchart of `workflow_chain_run`'s *Chain gate,
  review and wrap-up*. Correct while moving (plan **Facts** → *Review*): each stage runs its own
  pipeline and commit, and an overrunning quality batch is split.
- Replace with links: those items in `workflow_chain_run` (one line); the review sentences of
  `planning.md` *A chain run*; `feature_runbook` §6's restatement (keep the reviewer's
  actions). `workflow_git_and_github` keeps its labels and comment facts and links
  `[[workflow_review#Deferral]]`.
- Add a `workflow_review` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't move the wrap-up list: it stays in `workflow_chain_run` (02-02).
- Don't write the batch size or the rung cap: name the symbol or key (D8).
