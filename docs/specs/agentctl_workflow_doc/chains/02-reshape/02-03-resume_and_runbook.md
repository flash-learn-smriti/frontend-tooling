---
id: 02-03
title: Resumability and the runbook
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D2, D8, D16]
read: []
verify:
  - 'grep -q "^Agent-Override:" docs/workflow/workflow_resumability.md'
  - 'grep -q "SELF_HOSTING=1" docs/workflow/feature_runbook.md'
  - 'grep -q "just step-deps TOPIC=" docs/workflow/feature_runbook.md'
  - 'sed -n "/^## Quick reference/,\$p" docs/workflow/feature_runbook.md | grep -q "just status"'
  - '! grep -F "main checkout is clean" docs/workflow/feature_runbook.md'
  - '! grep -F "planning#A chain run" docs/workflow/feature_runbook.md'
  - '! grep -F "planning#Halts, resuming, rolling back" docs/workflow/feature_runbook.md'
  - '! grep -E "resume_within_minutes. \(5\)|infra_retry_minutes. \(30\)" docs/workflow/workflow_resumability.md'
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "docs(workflow): resumability and the runbook match the run"
---
# 02-03 · Resumability and runbook

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step.

## Goal

`workflow_resumability` is the one home for trailers, re-runs, halts, overrides and rollback,
and `feature_runbook` tells a human what to type, linking everything else.

## Do

- `docs/workflow/workflow_resumability.md`:
  - the trailer block adds `Agent-Chain`, `Agent-Review`, `Agent-Finding` and `Agent-Override`;
  - the override row lists every overridable halt (plan **Facts** → *Disputes*), linking
    `workflow_disputes` and `workflow_ladder`;
  - the hang row links `[[workflow_ladder#Budgets]]` for its keys;
  - every config value becomes its key only (`resume_within_minutes`, `infra_retry_minutes`,
    `stuck_after`, D8);
  - bring the frontmatter and add **In the code** and **Why**, to the concept-note shape.
- `docs/workflow/feature_runbook.md`, the fixes from plan **Facts** → *Lifecycle*:
  - *Before you start*: preflight checks the feature worktree and when it allows uncommitted
    changes;
  - §1: `SELF_HOSTING=1`, linking `workflow_self_hosting`;
  - §5: a human chain runs `just step-deps TOPIC=<topic> STEP=<CC-SS>` per step;
  - *Quick reference*: `just status`, `gh-sync` and `migrate-notes`.
- `feature_runbook`'s links to `planning#A chain run` and `planning#Halts, resuming, rolling
  back` retarget to `workflow_phases` and `workflow_resumability`.
- `docs/guides/planning.md` *Halts, resuming, rolling back*: the rules become a few lines of
  links to `workflow_resumability` headings. Keep the heading.

## Don't

- Don't move the halt table's "what to do" column out of the runbook: that is the runbook's job.
- Don't list every recipe in the runbook: the root `AGENTS.md` owns that.
