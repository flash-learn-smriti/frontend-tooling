---
title: Feature runbook
aliases:
  - runbook
  - how to ship a feature
tags:
  - workflow
  - runbook
status: current
related:
  - "[[planning]]"
  - "[[agentic_workflow]]"
  - "[[documentation]]"
---
# Feature runbook

The exact steps from an idea to a merged feature. Follow them in order. Do the numbered steps yourself; the **Script** and **Agent** steps run unattended.

Why each step exists: [[planning]] (the rules) and [[agentic_workflow]] (the design).

```mermaid
flowchart TD
    A["1 · Worktree<br/>just feature-start"] --> B["2 · Spec<br/>requirements.md"]
    B --> C["3 · Plan<br/>/plan-feature"]
    C --> D["4 · Publish<br/>just publish-plan"]
    D --> E["5 · Run chain<br/>just chain"]
    E --> F{"6 · Review<br/>and merge chain PR"}
    F -- "more chains" --> E
    F -- "last chain" --> G["7 · Merge feature PR → dev"]
    G --> H["8 · Clean up<br/>just feature-finish"]
```

## Before you start

- A GitHub issue exists for the feature. Note its number `<n>`.
- Pick a `<topic>`: `snake_case`, used for the folder, branch and worktree.
- `gh` is logged in, and `claude` runs on your machine.
- Your main checkout is clean. A dirty tree stops `just chain`.

## 1. Create the worktree

**Where:** main checkout (`frontend/`). **Who:** script.

```bash
just feature-start TOPIC=<topic> ISSUE=<n>
```

It creates the worktree `../frontend-wk-<topic>` on branch `feat-<topic>` from `dev`, with a
dummy `.env.dev`. It also commits `docs/specs/<topic>/requirements.md` there, rendered from the
template, so the spec is on the feature branch from the start and never on `dev`. If you drafted
the spec in the main checkout anyway, `feature-start` moves it in.

## 2. Write the spec

**Where:** the worktree. **Who:** you.

1. Open `../frontend-wk-<topic>/docs/specs/<topic>/requirements.md` in Obsidian.
2. Fill **Overview**, **Functional requirements** and the **acceptance examples** (`A1`, `A2` …).
   Each example must be checkable by a test.
3. Drop wireframes and images in `docs/specs/<topic>/assets/`.
4. Leave the metadata table and the **Progress** block alone. The workflow writes them.

> [!TIP]
> Vague requirements produce vague plans. The more examples you write now, the fewer questions Opus asks in step 3.

Template and rules: [[spec_requirements]], [[planning#The spec folder]].

Then start Claude in the worktree:

```bash
cd ../frontend-wk-<topic>
claude
```

Names and lifetimes of every branch and issue:
[[workflow_git_and_github]].

## 3. Plan with Opus

**Where:** the worktree. **Who:** you and Opus.

```text
/plan-feature <topic>
```

1. Answer every question. Opus hunts for contradictions, missing states, breakpoints and
   deletions.
2. Read what it writes: `plan.md` (**Decisions**, **Goals**, **Chains**) and the step files in
   `chains/NN-slug/`.
3. Push back on anything wrong. Each answer is locked in as a Decision (`D1` …).
4. Check the plan is valid:

   ```bash
   just plan-check TOPIC=<topic>
   ```

Fix every error before moving on. Step file format, sizing and `tdd` modes:
[[planning#Step files]]. Earlier planning mistakes: [[lessons/planner|planner lessons]].

> [!IMPORTANT]
> Planning writes markdown only. If a step touches UI, make sure it lists its `goldens:`.
> An undeclared golden change halts the run. See [[testing#Goldens]].

## 4. Publish the plan

**Where:** the worktree. **Who:** script.

```bash
just publish-plan TOPIC=<topic>
```

It commits the plan, opens one sub-issue per chain, and opens a **draft feature PR**
`feat-<topic>` → `dev`. Keep the PR link.

## 5. Run a chain

**Where:** the worktree. **Who:** script and agents.

```bash
just chain TOPIC=<topic> N=01
```

Chain `01` first, then `02` and so on. Per step the orchestrator runs
red → green → (snap) → polish → check, then the goal gate. After the last goal it runs the
chain gate, the benchmark, and a two-stage review. It ends by marking the chain PR ready
(label `agent:ready`). Phase details: [[planning#A chain run]].

- Leave the terminal running. A usage limit is slept through, not halted.
- **Stopped for any reason?** Re-run the same command. It resumes.
- `just chain` refuses to start chain `NN` until chain `NN-1` is merged.

### If it halts

A halt labels the chain PR `agent:halted` and comments a report on it.

1. Read the report on the chain PR.
2. Fix the cause by hand in the worktree.
3. Commit with these trailers:

   ```text
   Agent-Topic: <topic>
   Agent-Chain: <NN>
   Agent-Step: <CC-SS>
   Agent-Phase: human
   ```

4. Re-run `just chain TOPIC=<topic> N=<NN>`. That phase's gate runs first.

| Halt cause | What to do |
| --- | --- |
| Five rungs failed | Fix the code or the test by hand, as above. |
| Second test dispute | Read the arbiter's ruling; fix the spec or the test, as above. |
| Golden changed outside `snap` | Decide if the visual change is intended. Declare it in the step's `goldens:` or revert it. |
| Rebase conflict | Resolve it yourself; agents never do. |
| Spec was wrong (`spec-defect` issue) | Fix `requirements.md` or `plan.md`, commit with the trailers, re-run. |

Undo a step: `just rollback TOPIC=<topic> STEP=<CC-SS>` shows what it would do; add `YES=1` to
do it. Full rules: [[planning#Halts, resuming, rolling back]] and
[[workflow_resumability]].

## 6. Review and merge the chain PR

**Where:** GitHub. **Who:** you.

1. Open the chain PR (`feat-<topic>--NN` → `feat-<topic>`).
2. Read the review comments. Confirmed findings are already fixed; refuted ones are listed.
3. In **Files changed**, judge every golden image. This is the only visual review.
4. Check the benchmark table against the baselines. It is report-only.
5. **Squash-merge.** Merging is acceptance; you can't approve your own PR.
6. More chains? Go back to step 5 with `N=<NN+1>`.

> [!NOTE]
> A benchmark baseline only changes when you run `just bench-baseline`. Do that only after
> you've accepted a real slowdown or speedup.

## 7. Merge the feature PR

**Where:** GitHub. **Who:** you.

1. Open the feature PR (`feat-<topic>` → `dev`) once every chain is merged.
2. Check its chain checklist is fully ticked.
3. Mark it ready, then merge it into `dev`.

## 8. Clean up

**Where:** main checkout. **Who:** script.

```bash
just feature-finish TOPIC=<topic>          # shows what it would do
just feature-finish TOPIC=<topic> YES=1    # does it
```

It refuses unless `feat-<topic>` is merged into `dev`. Then it closes the issues, deletes the
chain and feature branches, and removes the worktree.

## Quick reference

| Step | Command | Where |
| --- | --- | --- |
| 1 | `just feature-start TOPIC=<topic> ISSUE=<n>` | main checkout |
| 2 | fill `docs/specs/<topic>/requirements.md` | worktree |
| 3 | `/plan-feature <topic>`, `just plan-check TOPIC=<topic>` | worktree |
| 4 | `just publish-plan TOPIC=<topic>` | worktree |
| 5 | `just chain TOPIC=<topic> N=<NN>` | worktree |
| 6 | review and squash-merge the chain PR | GitHub |
| 7 | merge the feature PR into `dev` | GitHub |
| 8 | `just feature-finish TOPIC=<topic> YES=1` | main checkout |

Helpers: `just progress TOPIC=<topic>` refreshes the Progress block. `just env-check` shows
the env keys without values. `dart run tool/agentctl/bin/agentctl.dart --help` lists every
command. Progress across all features: [[specs.base]] and [[steps.base]].
