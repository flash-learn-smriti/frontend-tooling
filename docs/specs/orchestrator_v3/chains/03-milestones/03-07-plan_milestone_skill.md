---
id: 03-07
title: plan-milestone skill and docs
goal: G6
packages: [tool/agentctl]
tdd: none
runner: human
workspace_red_ok: false
decisions: [D17, D18, D19, D21]
read: [.claude/skills/plan-feature/SKILL.md, docs/guides/planning.md, docs/workflow/agentic_workflow.md, docs/workflow/feature_runbook.md, docs/workflow/workflow_not_included.md]
verify: ["just docs-check"]
forbid: []
commit: "docs(workflow): plan-milestone skill"
---
# 03-07 · `/plan-milestone`

Part of [[specs/orchestrator_v3/plan|plan]] · goal G6 · format in [[specs/orchestrator_v3/notes/milestone_note|MilestoneNote]], formulas in [[specs/orchestrator_v3/notes/estimates|estimates]].

## Goal

You can take a vague goal ("app settings page") to a published milestone with features, dependencies, priorities and a timeline, with Opus doing the grilling.

## Do

- `.claude/skills/plan-milestone/SKILL.md` (frontmatter `name`, `description`): runs in the main checkout on `dev`; **Phase 1 grill** — goal, users, what "done" means, features (split until each is one `feat-` branch), what is out, dependencies, priorities, a step range per feature (reference: `planned_steps` in finished specs' requirements frontmatter; 10 steps ≈ one Pro day); lead with recommendations; offer existing Backlog issues (`gh issue list`) to adopt as `issue:`.
- Same skill: **Phase 2 write** `docs/milestones/<slug>.md` from `docs/_templates/milestone.md`; **Phase 3** show the schedule it implies and hand off `just publish-milestone SLUG=<slug>`; never commits or calls GitHub itself.
- `docs/guides/planning.md`: a **Milestones** section above the feature lifecycle — `/plan-milestone` → `just publish-milestone` → per feature `just feature-start ISSUE=<n>`.
- `docs/workflow/agentic_workflow.md`: lifecycle diagram gains the milestone stage; entry points gain `publish-milestone`; a skill is used where you're present (`/plan-feature`, `/plan-milestone`).
- `docs/workflow/feature_runbook.md`: milestone steps.
- `docs/workflow/workflow_not_included.md`: remove the "Milestones / Projects boards" row.
- Root `CLAUDE.md` / `AGENTS.md` Commands block: `just publish-milestone SLUG=<slug>`, `just feature-run TOPIC=<topic>`, `just restack TOPIC=<topic>`.

## Don't

- Don't let the skill create GitHub objects — that's the command's job (deterministic).
