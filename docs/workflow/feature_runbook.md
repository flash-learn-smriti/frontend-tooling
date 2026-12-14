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
    E --> F{"6 · Review the stack<br/>and merge chain PR"}
    F -- "more chains" --> E
    F -- "last chain" --> G["7 · Merge feature PR → dev"]
    G --> H["8 · Clean up<br/>just feature-finish"]
```

## Before you start

Working on a milestone? Plan it first, from the main checkout on `dev`: run `/plan-milestone <slug>`
(Opus grills you and writes `docs/milestones/<slug>.md`), review the note, then
`just publish-milestone SLUG=<slug>`. It commits the note to `dev` and creates the GitHub
milestone, one issue per feature (or adopts the `issue:` you named), the blocked-by links and the
board cards. Each feature then follows this runbook with its own `<n>`; re-running the command is
safe.

- One-time setup for the project board: `gh auth refresh -h github.com -s read:project,project`,
  then add a `Draft` option to the Smriti board's Status field by hand. Every command that writes
  the board checks the options first and stops naming what's missing. See
  [[workflow_git_and_github#Board]].
- A GitHub issue exists for the feature. Note its number `<n>`.
- Pick a `<topic>`: `snake_case`, used for the folder, branch and worktree.
- `gh` is logged in, and `claude` runs on your machine.
- Your feature worktree has no uncommitted changes: preflight checks it and stops on a dirty tree, except when resuming, when re-running an unchanged halt with `RETRY=1`, or with an override ([[workflow_resumability]]).

## 1. Create the worktree

**Where:** main checkout (`frontend/`). **Who:** script.

```bash
just feature-start TOPIC=<topic> ISSUE=<n>
```

It refuses while the issue is blocked by an open issue; add `FORCE=1` to start anyway (the
requirements table records it). Add `SELF_HOSTING=1` when the feature changes `tool/agentctl` itself ([[workflow_self_hosting#The flag]]). Board: Draft. It creates the worktree `../frontend-wk-<topic>` on branch `feat-<topic>` from `dev`, with a
copy of your `.env.dev` and `apps/smriti/tls/` (a dummy `.env.dev` if you have none). It also commits `docs/specs/<topic>/requirements.md` there, rendered from the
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
2. Read what it writes: `plan.md` (**Decisions**, **Chains**) and the step files in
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
`feat-<topic>` → `dev`. Keep the PR link. Board: Ready. The feature PR stays a draft until every
chain's PR is ready (step 5).

## 5. Run the chains

**Where:** the worktree. **Who:** script and agents.

```bash
just feature-run TOPIC=<topic>        # every chain that isn't ready or merged, in order
just chain TOPIC=<topic> N=<NN>       # or exactly one chain
```

`feature-run` starts chain `NN+1` on top of chain `NN`'s ready PR and stops at the first chain
that fails or halts; a chain run by hand (`runner: human` steps) ends it too, so finish that one, then re-run.
Review the chain PRs while it runs. `just status TOPIC=<topic>` shows what the run is doing, and
whether it is still alive; Ctrl-C or `kill -TERM` stops the agent and its sandbox cleanly, and
re-running resumes. Only one run at a time per topic and per machine.

Once every chain's PR is ready or merged, the feature PR turns ready too, and the whole stack is
ready for review. The last chain's wrap-up does this. If the last chain was run by hand,
re-running `just feature-run` does it instead.

Per chain: Per step the orchestrator runs the phases from `deps` to `check` ([[workflow_phases]]); a `runner: human` step is yours: run `just step-deps TOPIC=<topic> STEP=<CC-SS>` to apply its `deps:` and `version:` ([[workflow_dependencies#Human steps]]). After the last step it runs the chain gate, the
benchmark, and the review ([[workflow_review]]). It ends by marking the chain PR ready (label `agent:ready`).

- Leave the terminal running. A usage limit is slept through, not halted.
- A halt saying **step too big** means a phase hit a token budget ([[workflow_ladder#Budgets]]). Undo the step's committed
  phases (`just rollback`), split it in the plan so each part passes `plan-check`
  ([[planning#Step size]]) — or raise `budgets:` in `tool/agentctl/config.yaml` (a self-hosted run reads
  `config.yaml` from the trusted root, so a raise has no effect until it is merged into `dev`: [[workflow_self_hosting#Trusted root]]) — commit, and
  run the chain again.
- **Stopped for any reason?** Re-run the same command. It resumes.
- Chain `NN` refuses to start until chain `NN-1`'s PR is ready or merged.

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

A re-run with nothing changed since the halt (same commit, same uncommitted files, same step file)
stops at once, prints the report again and costs nothing. If you changed nothing on purpose, say
so: `just chain TOPIC=<topic> N=<NN> RETRY=1` (also on `feature-run`). After a spent ladder it
makes one attempt at the last rung.

When the gate is wrong and the work is right (the report and the agent's own notes say so), overrule
it once instead of patching `agentctl`:
`just OVERRIDE=<CC-SS>/<red|green|polish|check> REASON="<why>" chain TOPIC=<topic> N=<NN>`. Only the
unit the halt names, and only after a gate verdict; the commit and the PR record it.

| Halt cause | What to do |
| --- | --- |
| The ladder failed, or the phase is **stuck** (the same gate failure again and again) | Fix the code or the test by hand, as above; a stuck halt often means the gate is wrong, so check that before the work (`OVERRIDE=` replaces one verdict). |
| A dispute past `disputes_per_step` (`implementer_wrong` rulings do not count; [[workflow_disputes#Limits]]) | Read the arbiter's ruling; fix the spec or the test, as above. |
| A second `spec_wrong` in a step | The step was already amended once ([[workflow_amendment#Limits]]). Fix the step file by hand (the spec-defect issue says what is wrong), commit with the trailers, re-run. |
| A refused amendment | The plan-amender could not fix the step ([[workflow_amendment#Refusal]]). Read the spec-defect issue, fix the step file by hand, commit with the trailers, re-run. |
| Two disputes in a row from agents that are not arbitrated | Read both reports. Fix the code or the test by hand, or `OVERRIDE=` the gate if it is wrong. |
| Infrastructure (`⚠️ Chain run stopped: infrastructure`, exit 3) | Nothing to fix. Re-run unchanged once the network or GitHub is back; `just chain` and `just feature-run` already re-run once on their own. A `crash-*.log` named in the report is an orchestrator bug: send it on. |
| Golden changed outside `snap` | Decide if the visual change is intended. Declare it in the step's `goldens:` or revert it. |
| Restack conflict, or a squash-merged, closed or out-of-order lower chain | Resolve or fix it yourself, then re-run; agents never do. |
| Spec was wrong (`spec-defect` issue) | Fix `requirements.md` or `plan.md`, commit with the trailers, re-run. |
| Spec was amended (`amended` issue) | Review the amend commit ([[workflow_amendment#What it commits]]) in the chain PR; revert or adjust it by hand if it is wrong. |

Undo a step: `just rollback TOPIC=<topic> STEP=<CC-SS>` shows what it would do; add `YES=1` to
do it. Full rules: [[workflow_resumability]].

## 6. Review and merge the chain PR

**Where:** GitHub. **Who:** you.

Review the stack bottom-up. Start at the feature PR (`feat-<topic>` → `dev`), then chain 01,
chain 02 and so on. The feature PR is reviewed first but merged last (step 7).

1. Open the chain PR (`feat-<topic>--NN` → the chain below it, or `feat-<topic>` for chain 01).
2. Read the review comments. Confirmed findings are already fixed; refuted ones are listed; deferred ones are left for you ([[workflow_review#Deferral]]).
3. In **Files changed**, judge every golden image. This is the only visual review.
4. Check the benchmark table against the baselines. It is report-only.
5. **Fix by hand what you find.** Agents never act on review comments. Commit the fix on the
   chain branch with an `Agent-Phase: human` commit and push; the next restack carries it up.
6. **Merge with a merge commit, bottom-up** (never squash). Merging is acceptance; you can't
   approve your own PR.
7. After merging, `just restack TOPIC=<topic>` retargets the PRs above and merges the feature
   branch into them. A chain preflight does the same.

### Fixing a lower chain while an upper one runs

The chain that is running holds the feature worktree, so fix the lower chain from a second one:

```bash
git worktree add ../frontend-wk-<topic>-fix feat-<topic>--NN
# fix, commit with the Agent-* human trailers, push, then remove the worktree
git worktree remove ../frontend-wk-<topic>-fix
```

The chain above receives the fix at its next chain boundary or `just restack`.

> [!NOTE]
> A benchmark baseline only changes when you run `just bench-baseline`. Do that only after
> you've accepted a real slowdown or speedup.

## 7. Merge the feature PR

**Where:** GitHub. **Who:** you.

1. Open the feature PR (`feat-<topic>` → `dev`) once every chain is merged.
2. Check its chain checklist is fully ticked.
3. Merge it into `dev`. It is already ready: it turned ready with the last chain.

## 8. Clean up

**Where:** main checkout. **Who:** script.

```bash
just feature-finish TOPIC=<topic>          # shows what it would do
just feature-finish TOPIC=<topic> YES=1    # does it
```

It refuses unless `feat-<topic>` is merged into `dev`. Then it closes the issues, deletes the
chain and feature branches, and removes the worktree. Board: Done.

## Quick reference

| Step | Command | Where |
| --- | --- | --- |
| 0 | `/plan-milestone <slug>`, `just publish-milestone SLUG=<slug>` (optional, per milestone) | main checkout on `dev` |
| 1 | `just feature-start TOPIC=<topic> ISSUE=<n>` | main checkout |
| 2 | fill `docs/specs/<topic>/requirements.md` | worktree |
| 3 | `/plan-feature <topic>`, `just plan-check TOPIC=<topic>` | worktree |
| 4 | `just publish-plan TOPIC=<topic>` | worktree |
| 5 | `just feature-run TOPIC=<topic>` (or `just chain TOPIC=<topic> N=<NN>`) | worktree |
| 5 (human step) | `just step-deps TOPIC=<topic> STEP=<CC-SS>` | worktree |
| 6 | review the stack bottom-up from the feature PR; merge the chain PRs with a merge commit, bottom-up; `just restack TOPIC=<topic>` | GitHub, worktree |
| 7 | merge the feature PR into `dev` | GitHub |
| 8 | `just feature-finish TOPIC=<topic> YES=1` | main checkout |
| — | `just status TOPIC=<topic>` (what the run is doing, or DEAD) | worktree |
| — | `just gh-sync TOPIC=<topic>` (re-links issues and PRs, board cards, checklists and the feature PR's chain list) | worktree |
| — | `just migrate-notes TOPIC=<name>` (convert a finished old-format spec to notes) | main checkout |
| — | `just estimates` (median steps per day of the finished features) | anywhere |

Helpers: `just progress TOPIC=<topic>` refreshes the Progress block. `just env-check` shows
the env keys without values. `dart run tool/agentctl/bin/agentctl.dart --help` lists every
command.
