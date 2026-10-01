---
id: 04-07
title: lifecycle docs and estimates base
goal: G8
packages: [tool/agentctl]
tdd: none
runner: human
workspace_red_ok: false
decisions: [D14, D16, D19, D21, D22, D23]
read: [docs/guides/planning.md, docs/workflow/agentic_workflow.md, docs/workflow/workflow_git_and_github.md, docs/workflow/feature_runbook.md, docs/workflow/workflow_reporting_and_docs.md]
verify: ["just docs-check"]
forbid: []
commit: "docs(workflow): board lifecycle and estimates"
---
# 04-07 · Lifecycle docs

Part of [[specs/orchestrator_v3/plan|plan]] · goal G8 · rules in [[specs/orchestrator_v3/notes/board|Board]] and [[specs/orchestrator_v3/notes/estimates|estimates]].

## Goal

Everything the board and estimates do is documented where you and the planners look.

## Do

- `docs/bases/estimates.base`: files in `specs` tagged `spec`; columns topic, status, estimate_steps, planned_steps, estimate_days, planned_days, actual_days, steps_per_day_actual.
- `docs/workflow/workflow_git_and_github.md`: a **Board** section — the Smriti project, items are feature issues, the transition table, `Draft` added by hand, the `project` scope; milestone on feature PR, chain issues and chain PRs; feature and chain "blocked by" links.
- `docs/workflow/agentic_workflow.md` and `docs/guides/planning.md`: board status next to each lifecycle stage; `FORCE=1` on `feature-start`; `just estimates`.
- `docs/workflow/workflow_reporting_and_docs.md`: the drift report comment and the estimate frontmatter keys.
- `docs/workflow/feature_runbook.md`: one-time setup (`gh auth refresh -h github.com -s read:project,project`, add `Draft` to the board's Status field).
- `.claude/skills/plan-milestone/SKILL.md`: run `just estimates` at the start of Phase 1 and use its recommended steps/day.

## Don't

- Don't document dates as working days — they're calendar days (D21).
