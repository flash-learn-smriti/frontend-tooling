---
id: 08-03
title: "The workflow docs' spec-defect lines"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D15, D24, D25]
read: []
verify:
  - "grep -q 'amended' docs/workflow/workflow_git_and_github.md"
  - "grep -q 'plan-amender' docs/workflow/workflow_chain_run.md"
  - "grep -q 'amended' docs/workflow/feature_runbook.md"
  - "grep -q 'spec-amendment-issue.md' docs/workflow/workflow_reporting_and_docs.md"
  - "grep -q 'human' docs/workflow/workflow_roles_and_models.md"
  - just docs-check
commit: "docs: the workflow docs describe the amended spec-defect issue"
---
# 08-03 · Workflow docs

Part of [[specs/agentctl_amend_spec/plan|plan]] · a [[specs/agentctl_amend_spec/notes/human_chain|human chain]] step.

## Goal

The workflow docs no longer say a `spec_wrong` ruling always halts, nor that a phase budget
outlives a human fix.

## Do

- `docs/workflow/workflow_git_and_github.md`:
  - the *Spec-defect issue* row: also opened, labelled `amended`, when the plan-amender amends the step;
  - the labels list: add `amended`.
- `docs/workflow/workflow_chain_run.md`: the mermaid "Spec wrong" node reads "plan-amender amends
  the step, or a spec-defect issue and a halt", and the **Spec wrong:** bullet below it says the
  same.
- `docs/workflow/workflow_reporting_and_docs.md`: a template-table row for
  `spec-amendment-issue.md` beside `spec-defect-issue.md`.
- `docs/workflow/feature_runbook.md`: next to the "Spec was wrong" row, a row for an `amended`
  issue: review the amend commit in the chain PR, and revert or adjust it by hand if it is wrong.
  Its "step too big" row: a human fix commit restarts the phase budget, and the halt names which
  budget ran out.
- The budget lines of `docs/workflow/workflow_roles_and_models.md` and
  `docs/workflow/workflow_enforcement.md`: the same two facts.

## Don't

- Don't edit `docs/workflow/workflow_decisions.md`: it is history (D15).
- Don't restructure these docs: the milestone's `agentctl_docs` rewrites them.
