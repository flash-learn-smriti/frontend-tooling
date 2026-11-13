---
id: 01-07
title: The amendment note
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D10, D16, D17, D18]
read: []
verify:
  - 'test "$(grep -l -F "one amendment per step" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_amendment.md'
  - 'test "$(grep -l -F "amendableKeys" docs/guides/planning.md docs/workflow/*.md | grep -v -e workflow_decisions -e workflow_sandbox_findings)" = docs/workflow/workflow_amendment.md'
  - 'grep -q "\[\[workflow_amendment" docs/guides/planning.md'
  - 'grep -q "\[\[workflow_amendment" docs/workflow/agentic_workflow.md'
  - '! grep -F "amendment_limits" docs/guides/planning.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): one note for the plan amendment"
---
# 01-07 · Amendment

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step · writes a [[specs/agentctl_workflow_doc/notes/concept_note|concept note]].

## Goal

`docs/workflow/workflow_amendment.md` says when the plan-amender runs, what it may change and
what happens when it can't.

## Do

- Create `docs/workflow/workflow_amendment.md` in the concept-note shape, with
  `## When it runs`, `## Limits`, `## What it commits` and `## Refusal`. *Limits* names
  `amendableKeys` and `amendLineLimit`, which paths it may edit, and the phrase
  `one amendment per step` verbatim. Check `SpecDisputes.amend` for which phases (green, and
  red and check) call it, and state that.
- Move in the amendment sentences of `planning.md` (the `[[specs/agentctl_amend_spec/notes/amendment_limits|limits]]`
  link included, which now goes under the note's **Why**) and of `workflow_chain_run`
  (anything 01-06 left). Correct while moving (plan **Facts** → *Amendment*).
- Replace with links: `planning.md`'s sentence (to `[[workflow_amendment]]`); the plain
  "amendment" text in `workflow_disputes`; the "amended" rows of `feature_runbook` and
  `workflow_git_and_github` (each keeps its own job, the action or the issue, plus a link).
- Add a `workflow_amendment` row to `agentic_workflow`'s *Where to read next*.

## Don't

- Don't edit `docs/specs/agentctl_amend_spec/notes/amendment_limits.md` (D10).
- Don't write the numeric limit: name `amendLineLimit` (D8).
