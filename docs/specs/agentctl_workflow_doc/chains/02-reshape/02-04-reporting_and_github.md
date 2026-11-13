---
id: 02-04
title: Reporting and GitHub notes
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D3, D16]
read: []
verify:
  - '! grep -F "## Plan format changes" docs/workflow/workflow_reporting_and_docs.md'
  - 'grep -q "^title: Cost, templates and lessons" docs/workflow/workflow_reporting_and_docs.md'
  - 'grep -q "review-summary.md" docs/workflow/workflow_reporting_and_docs.md'
  - 'grep -q "spec_behaviour" docs/workflow/workflow_reporting_and_docs.md'
  - 'sed -n "/^## Issue and PR bodies/,\$p" docs/workflow/workflow_git_and_github.md | grep -q "Deferred findings"'
  - 'grep -q "Overrides" docs/workflow/workflow_git_and_github.md'
  - 'grep -qx "## Estimates and the drift report" docs/workflow/workflow_reporting_and_docs.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): reporting and GitHub notes match the templates"
---
# 02-04 · Reporting and GitHub

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step.

## Goal

`workflow_reporting_and_docs` covers cost, templates and lessons, with no plan-format history,
and `workflow_git_and_github` names every section the chain PR carries.

## Do

- `docs/workflow/workflow_reporting_and_docs.md`:
  - delete `## Plan format changes (for /plan-feature)`; `planning.md` owns the format;
  - frontmatter `title` and the H1 become "Cost, templates and lessons";
  - *Templates*: add a `review-summary.md` row, and replace the spec-template sentence with what
    `docs/_templates/` holds and which template code reads (plan **Facts** → *Lifecycle*);
  - check every symbol it names against the code (D16).
- `docs/workflow/workflow_git_and_github.md`: the chain PR body list adds *Deferred findings*
  (linking `[[workflow_review#Deferral]]`) and *Overrides* (linking `[[workflow_resumability]]`).
- `agentic_workflow`'s *Where to read next* row for `workflow_reporting_and_docs` drops "plan
  format".

## Don't

- Don't describe how lessons are capped or merged in *Lessons log*: link
  `[[workflow_roles_and_models#scribe]]`, which owns it.
- Don't rename `workflow_reporting_and_docs.md` or its *Estimates and the drift report*,
  *Templates*, *Lessons log* or *Run notes* headings: other notes link them (D3).
