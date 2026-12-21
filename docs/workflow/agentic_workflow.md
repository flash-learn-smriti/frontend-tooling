---
title: Agentic workflow
aliases:
  - agent workflow
tags:
  - workflow
status: current
related:
  - "[[planning]]"
  - "[[feature_runbook]]"
  - "[[documentation]]"
---
# Agentic Workflow

Design of the frontend agent workflow: what it must guarantee, how a feature moves from a spec to a merged PR, and which mechanism enforces each rule. This note is the hub; the detail lives in the notes listed under [[#Where to read next]]. The orchestrator is built (see [[workflow_architecture]]); [[planning]] is the agents' short version of this design, and [[feature_runbook]] is the step-by-step you follow.

Decisions W1–W76 are in [[workflow_decisions]]; later decisions are in their specs' decision notes, which each concept note links under **Why**. The ones with source **P** came from the design session and were never answered explicitly, so audit them.

## Requirements

All five are **hard requirements**. They hold with no exceptions and settle every trade-off in the design.

1. **Deterministic wherever possible.** The entire workflow executes the same way, following the same ordered steps, every single time. Coded scripts are best for enforcing determinism: `just` recipes or `agentctl`, wherever and whenever possible.
   - Code decides every transition, gate and merge precondition, never a model.
   - Hooks and the sandbox constrain what an agent can do before, during and after each action.
   - Models write code, tests and findings, and nothing else. Their *output* is not deterministic and isn't expected to be.
2. **Quality.** Enforce quality through hooks, test-driven development and review. Wherever possible, coded checks (tests, analyzer, format, import boundaries, diff coverage) decide whether everything is OK.
3. **Cost.** Use the least powerful model and the lowest reasoning effort the work needs. If a Haiku-level model can do something, don't put Opus on it; the one role that starts above the lowest rung is the test-writer ([[workflow_ladder#Start rungs]]). Cost means **tokens**. We're on the Max plan, so dollar figures are notional.
   - No agent exists just to run a script.
   - Escalation to a stronger model is earned by failing a gate, not assumed up front.
4. **Documentation.** Document anything useful for humans or agents, from templates wherever possible. All prose lives in the `docs/` Obsidian vault ([[documentation]]), and `agentctl docs-check` keeps its links, names and folders valid.
5. **Resumability.** Workflows are resumable at the most granular level without affecting quality. Plans have usage limits and a run can be cut off midway, so loss of work is kept as small as possible. Re-running the same command continues from where it stopped, and the system, not the operator, fills the gaps.

### Which mechanism serves which requirement

```mermaid
flowchart LR
    r1(["1 Deterministic"])
    r2(["2 Quality"])
    r3(["3 Cost"])
    r4(["4 Documentation"])
    r5(["5 Resumability"])

    r1 --- m1["agentctl gates<br/>just recipes"]
    r1 --- m2["hooks + sandbox"]
    r2 --- m3["red → green → polish → check<br/>diff coverage · two-stage review"]
    r2 --- m1
    r3 --- m4["escalation ladder<br/>fresh retries · token budgets"]
    r3 --- m5["no agent to run a script"]
    r4 --- m6["templates · docs-check<br/>lessons log"]
    r5 --- m7["git trailers per phase<br/>ledger · session resume"]

    m1 --> wf1["workflow_gates"]
    m3 --> wf2["workflow_phases<br/>workflow_review"]
    m2 --> wf3["workflow_enforcement"]
    m4 --> wf4["workflow_ladder"]
    m6 --> wf5["workflow_reporting_and_docs"]
    m7 --> wf6["workflow_resumability"]
```

## Lifecycle at a glance

```mermaid
flowchart TD
    milestone["<b>you + Opus, then script</b> · /plan-milestone, then just publish-milestone SLUG=#lt;slug#gt;<br/>docs/milestones note committed to dev; GitHub milestone, issues, blocked-by links, board cards"]
    start["<b>script</b> · just feature-start TOPIC=#lt;topic#gt; ISSUE=#lt;n#gt;<br/>board → Draft · worktree, feat-#lt;topic#gt; from dev, requirements.md, dummy .env.dev, codegen<br/>refuses while a blocker is open, unless FORCE=1"]
    spec["<b>you</b> · fill requirements.md<br/>inside the worktree"]
    plan["<b>you + Opus</b> · /plan-feature #lt;topic#gt;<br/>inside the worktree; interactive"]
    publish["<b>script</b> · just publish-plan TOPIC=#lt;topic#gt;<br/>board → Ready · commit plan, chain sub-issues, draft PR → dev"]
    chain["<b>script</b> · just feature-run TOPIC=#lt;topic#gt;<br/>board → In progress, then In review with the last chain (actuals, drift report, feature PR ready)<br/>every chain in order, each on the previous chain's PR:<br/>preflight → steps → chain gate → bench → review → wrap-up"]
    review["<b>you</b> · review the chain PRs while it runs<br/>fix comments by hand on the chain branch"]
    merge["<b>you</b> · merge the chain PRs, bottom-up<br/>with a merge commit (acceptance)"]
    restack["<b>script</b> · just restack TOPIC=#lt;topic#gt;<br/>retarget and merge the chains above"]
    dev["<b>you</b> · merge feat-#lt;topic#gt; → dev"]
    finish["<b>script</b> · just feature-finish TOPIC=#lt;topic#gt;<br/>board → Done · close issues, delete branches, remove worktree"]

    milestone --> start --> spec --> plan --> publish --> chain --> review --> merge --> restack --> dev --> finish
```

`just feature-run` loops over the chains while you review: chain NN+1 starts as soon as chain NN's PR is ready (open, not draft) or merged, branches from it and targets its PR at it, and the run stops at the first chain that fails or halts. `just chain` runs one chain. Review comments are never acted on by agents; you fix them by hand and `restack` carries the fix up.

A skill is used only where you are present (`/plan-feature`, `/plan-milestone`). Everything unattended is driven by the `agentctl` orchestrator (Dart, `tool/agentctl/`). It launches each agent as a separate headless `claude -p` process and runs every gate as a plain subprocess. Every entry point is a `just` recipe: `just` lists them, the root `AGENTS.md` Commands block explains them, and the feature recipes run through the trusted launcher ([[workflow_self_hosting#Launcher and recipes]]).

### Who acts at each stage

```mermaid
flowchart LR
    subgraph you["you"]
        y0["plan the milestone"]
        y1["fill requirements"]
        y2["plan with Opus"]
        y3["merge chain PRs"]
        y4["merge feature PR"]
    end
    subgraph script["scripts (no model)"]
        s0["publish-milestone"]
        s1["feature-start · publish-plan"]
        s2["gates · sandbox · git · gh"]
        s3["feature-finish"]
    end
    subgraph agents["agents (headless claude -p)"]
        a1["write tests"]
        a2["write code"]
        a3["judge"]
        a4["amend the plan"]
        a5["write text"]
    end
    y0 --> s0 --> y1 --> s1 --> y2 --> s2
    s2 <--> a1
    s2 <--> a2
    s2 <--> a3
    s2 <--> a4
    s2 <--> a5
    s2 --> y3 --> y4 --> s3
```

Roles, by what they do, in [[workflow_roles_and_models]]:
- write tests: [[workflow_roles_and_models#test-writer]]
- write code: [[workflow_roles_and_models#implementer]], [[workflow_roles_and_models#lint-fixer]], [[workflow_roles_and_models#fixer]]
- judge: [[workflow_roles_and_models#arbiter]], [[workflow_roles_and_models#spec-reviewer]], [[workflow_roles_and_models#quality-reviewer]], [[workflow_roles_and_models#skeptic]], [[workflow_roles_and_models#diagnostician]]
- amend the plan: [[workflow_roles_and_models#plan-amender]]
- write text: [[workflow_roles_and_models#scribe]], [[workflow_roles_and_models#lesson-scribe]]

## Where to read next

**Concepts**

| Note | What it covers |
| --- | --- |
| [[workflow_gates]] | what each gate checks, its verdict keys, which failures halt |
| [[workflow_phases]] | the phases of a step and a chain, who runs each one, what each commits |
| [[workflow_tdd_modes]] | what the run does for each `tdd:` mode |
| [[workflow_roles_and_models]] | every agent role and its model |
| [[workflow_ladder]] | the escalation ladder, start rungs, same-failure rule and budgets |
| [[workflow_disputes]] | who may dispute a test or a gate, who rules, what each ruling does, when disputes halt |
| [[workflow_amendment]] | when the plan-amender runs, what it may change, what a refusal does |
| [[workflow_review]] | the chain-end review: stages, skeptic, fixes, deferral |
| [[workflow_dependencies]] | how a step's `deps:` and `version:` reach the pubspecs, and the guard that keeps agents out |
| [[workflow_enforcement]] | hooks, permissions, the two sandboxes and the protected paths |
| [[workflow_self_hosting]] | the self-hosting flag, the trusted root, the launcher, the chain gate under the flag and the coverage floor |
| [[workflow_architecture]] | how `tool/agentctl` is put together: the areas, a chain run in code, adding a phase, gate, command or role, the tests |

**The run**

| Note | What it covers |
| --- | --- |
| [[workflow_chain_run]] | preflight, steps, chain gate, review and wrap-up in order |
| [[workflow_resumability]] | git trailers, the ledger, interruption handling, rollback |
| [[workflow_git_and_github]] | branches, worktrees, labels, issue and PR bodies |
| [[workflow_reporting_and_docs]] | cost reporting, templates, lessons log |

**How-to**

| Note | What it covers |
| --- | --- |
| [[feature_runbook]] | the step-by-step you follow, from spec to clean-up |
| [[workflow_terminology]] | feature, chain, step, phase, gate, rung; a worked example |

**History**

| Note | What it covers |
| --- | --- |
| [[workflow_decisions]] | decisions W1–W76 |
| [[workflow_sandbox_findings]] | verified probe results |
| [[workflow_not_included]] | ideas rejected or deferred, and what was adopted from others |
