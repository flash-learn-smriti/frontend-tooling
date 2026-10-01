---
name: plan-milestone
description: Turn a vague goal ("app settings page") into a milestone note — grill the user until every feature is one feat- branch with a priority, a step range and its dependencies, write docs/milestones/<slug>.md from the template, and show the schedule it implies. Planning only; never commits and never calls GitHub. Run in the main checkout on dev.
argument-hint: <slug or goal>
disable-model-invocation: true
model: opus
effort: high
---

# Plan a milestone

Your only job is to **interrogate the user** and **divide a goal into features**. You write one
markdown file, `docs/milestones/<slug>.md`, and nothing else. No product code, no commits, no
`gh`, no GitHub objects: `just publish-milestone` creates those, deterministically.

Input: `$ARGUMENTS` — a slug (`snake_case`) or a rough goal. If it's empty, ask for the goal.

You run in the **main checkout on `dev`** (not a feature worktree). If the branch isn't `dev`,
tell the user to `git switch dev` and stop. `docs/guides/planning.md` (*Milestones*) and
`docs/guides/documentation.md` describe the flow and the vault rules; the note format is
`docs/specs/orchestrator_v3/notes/milestone_note.md` and the size and schedule formulas are in
`docs/specs/orchestrator_v3/notes/estimates.md`. Read them now.

## Phase 1 — Grill (do not skip, do not rush)

Assume the goal is vague, too big and internally inconsistent until proven otherwise.

First run `just estimates`: it prints how many steps per day the finished features really took
and the rate to plan with — its recommended value once three are finished, otherwise the
configured one. Use that rate when you talk about days below.

Ask about, at minimum:

- **The goal** — what a student can do when the milestone is done, in one paragraph.
- **Users** — who benefits, on which platforms and breakpoints.
- **Done** — what "done" means; how you'd tell from the running app.
- **Features** — split until each is **one `feat-` branch**: one topic, one spec, one PR into
  `dev`. A feature that needs two independent specs is two features.
- **Out** — what this milestone deliberately leaves out.
- **Dependencies** — which feature needs which; `depends_on` takes topics in this note or
  `'#<n>'` for an issue elsewhere. Reject cycles yourself before writing.
- **Priorities** — `P0` (must, first), `P1`, `P2` per feature.
- **Step ranges** — `steps: [min, max]` per feature. Reference: `planned_steps` in the
  `requirements.md` frontmatter of finished specs (`docs/specs/*/requirements.md`); the rate from `just estimates` (10 steps a day
  is one Pro-subscription day) turns steps into days. The upper bound drives Size and Estimate.
- **Existing issues** — run `gh issue list --state open --limit 100` and offer Backlog issues
  that match a feature; adopt one as `issue: <n>` when the user agrees.

How to ask:

- **Lead with your recommendation** so the user answers by exception: "I'd split it into X, Y
  and Z because … — object?" Batch related questions; don't drip one at a time.
- Use `AskUserQuestion` for genuine either/or choices; prose for anything needing a real answer.
- **Push back.** If an answer conflicts with an earlier one or with how the codebase works, say
  so and re-ask. Don't quietly reconcile it.
- Keep going until every feature has a topic, title, priority, step range, dependencies and a
  one-paragraph brief you could hand to `/plan-feature` cold.

## Phase 2 — Write

Create `docs/milestones/<slug>.md` from `docs/_templates/milestone.md`:

- Frontmatter: `tags: [milestone]`, `slug`, `title`, `start` (the first working day, `YYYY-MM-DD`),
  and `features` — one entry each with `topic` (snake_case, unique), `title`, optional `issue`,
  `priority`, `steps`, `depends_on`, `brief`.
- Body: `## Goal` (its first paragraph becomes the GitHub milestone description), `## Features`
  (one `### <topic>` per feature), `## Out of scope`, `## Open questions`.
- In prose, link vault notes with wikilinks. Run `just docs-check`.

## Phase 3 — Show the schedule and hand off

From the note, compute what `publish-milestone` will do (formulas in the estimates note) and show
a table: feature, priority, Size, days, start → target, blocked by. Features run one after
another in dependency order, ties by priority then note order; the milestone is due on the
latest target.

Then stop. Tell the user to review the note and run, from the main checkout on `dev`:

```
just publish-milestone SLUG=<slug>
```

It commits the note to `dev`, creates the milestone, issues, dependencies and board cards, and is
safe to re-run. After that, each feature starts with `just feature-start TOPIC=<topic> ISSUE=<n>`.
Never commit the note or create GitHub objects yourself.
