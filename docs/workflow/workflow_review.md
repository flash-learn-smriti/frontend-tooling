---
title: The chain review
aliases:
  - review
  - chain review
  - skeptic
  - deferred findings
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_gates]]"
  - "[[workflow_roles_and_models]]"
  - "[[workflow_git_and_github]]"
---
# The chain review

How a chain is reviewed after its chain gate and the report-only bench ([[workflow_gates#chain gate]], [[workflow_gates#bench]]): two stages of reviewers, a skeptic that attacks their findings, one fixer per confirmed finding, and a deferral for what the fixer cannot fix. Part of the [[agentic_workflow]] and of the [[workflow_chain_run]]; the wrap-up that follows is in the chain run.

```mermaid
flowchart LR
    cg["chain gate + bench"] --> s1["<b>Stage 1</b> spec compliance<br/>per step"]
    s1 --> p1["skeptic · post · fixes<br/>chain gate if a fix landed<br/>review commit"]
    p1 --> s2["<b>Stage 2</b> code quality<br/>per batch"]
    s2 --> p2["skeptic · post · fixes<br/>chain gate if a fix landed<br/>review commit"]
    p2 --> wrap["wrap-up"]
```

Each box after a reviewer is the same pipeline, shown in full below.

```mermaid
flowchart LR
    f["findings of one reviewer run"] --> sk["<b>Skeptic</b>"]
    sk -- "refuted" --> drop(["dropped"])
    sk -- "survives" --> post["inline PR comment"]
    post --> fx["<b>fixer</b>, one per finding<br/>ladder up to rung <code>review_max_rung</code>"]
    fx -- "quick gate green" --> fixed["review-fix commit"]
    fx -- "still red at the cap" --> def["discard its work<br/>review-defer commit<br/>reply on the PR comment"]
    fixed --> cg2["chain gate again<br/>(only if a fix was committed)"]
    def --> cg2
```

## Stages

The review has two stages, spec compliance and then code quality. **Each stage runs its own pipeline:** its reviewers, its skeptic, the posting of its comments, its fixes, its own chain gate and its own review commit (`Agent-Phase: review`). So the quality stage reviews the code as the spec stage's fixes left it. A finished stage is not run again ([[workflow_resumability]]).

## Spec compliance

One [[workflow_roles_and_models#spec-reviewer|spec-reviewer]] per step. Each gets its step file and that step's diff in the brief, and checks them against the Decisions and `requirements.md` examples the step cites. It catches drift and misses: blocking issues only, no style. `characterize` steps are skipped, since their code predates the chain. A diff too long for the brief goes in as a stat plus the command to read it, with generated files and lockfiles left out. Each finished step review is saved, so a halted run resumes at the next step.

## Code quality

The chain diff is split into batches, whole packages where they fit, and one [[workflow_roles_and_models#quality-reviewer|quality-reviewer]] reviews each batch ([[workflow_decisions#W56: The quality review runs in batches|W56]]). It covers conventions (architecture, DI, l10n, design system), test strength (vacuous assertions) and simplicity, and is told to flag only real defects, not to hunt for gaps. **A batch whose reviewer overruns its budget is split:** it is reviewed again in two halves.

## Skeptic

One [[workflow_roles_and_models#skeptic|skeptic]] per reviewer run ([[workflow_decisions#W69: One skeptic per reviewer run|W69]]). All findings of one reviewer run (a step's spec review, or a quality batch) go to a single fresh skeptic session with that run's diff, and it returns a verdict per finding id. A run of more than `skeptic_batch` findings is split in order. A finding with no verdict goes to one more skeptic, and if that returns none either it survives. Each verdict is recorded in the ledger (`kind: verdict`, with category, title, file and rule). Only unrefuted findings survive, and they are posted as inline PR review comments.

Each finding has a `rule`: a `smriti/<id>` that would have caught it, or `judgment`. The reviewer briefs list the shipped ids (the lint and change rules of ws_runner, from `rule_ids.dart`), and a shipped id on a confirmed finding is a rule bug.

## Fixes

Every confirmed finding gets **one `fixer` run**, never a pin-then-fix pair, on the ladder up to rung `review_max_rung` and with no diagnosis ([[workflow_decisions#W70: Review fixes are one fixer run each, and a finding it cannot fix is deferred|W70]]). Each finding is its own run: a failure is attributed to it, and one bad finding does not discard the others' fixes.

- The gate is `quick`, with `--since`, `--require-new-test` and `--allow-removed` where the finding calls for them: [[workflow_gates#quick]]. A finding may list `remove_tests`, written to a JSON file in the state dir for `--allow-removed`. Only a skeptic-confirmed finding can supply the list, and the skeptic sees the field, so a wrong one is refuted with the finding.
- A green fix is a `review-fix` commit.
- The chain gate runs again after a stage's fixes only if at least one fix, or a hand fix, was committed.
- The same fixer also fixes clone findings, before the chain gate ([[workflow_gates#chain gate]]). Clone findings sharing the same file pair (or the same file) go to one fixer run as a batch: one ladder climb, one commit listing every id in `Agent-Finding: C-1, C-2`, and a deferral defers the whole batch. A commit counts for each id in its trailer.

## Deferral

**A finding the fixer cannot fix by the rung cap is deferred, not a halt.** That covers a spent ladder at the cap, a gate that failed the same way `stuck_after` times, two disputes in a row, and a step too big. The orchestrator:

1. discards the attempt (`git restore` and `git clean -fd`, only under `packages`, `apps` and `pubspec.lock`; never `-x`, so ignored build output and the env files survive),
2. commits an empty `review-defer` commit, so a re-run on any machine does not retry it,
3. records `{kind: deferred, id, reason}` in the ledger,
4. replies on the finding's inline PR comment ("**Not fixed by the agent** — <reason>. Left for the reviewer.", then the finding's id, title and file), or in a plain PR comment when it has none, as for a clone finding,
5. carries on with the next finding.

A halt that is not the ladder giving up (a protected path, a secret, a golden outside snap, the infrastructure, the chain token budget, a gate that cannot run) still halts. Deferred findings end up in the wrap-up's **Deferred findings** table and the `agent:deferred` label ([[workflow_git_and_github]]).

## Re-runs

A finding with a `review-fix`, `review-defer` or `human` commit is skipped on a re-run, and a stage with its `review` commit is not reviewed again. Review comments are never acted on by agents: you fix them by hand on the chain branch ([[feature_runbook]]).

## In the code

- `ReviewPipeline.runReview` runs one stage; `ChainRun` calls it for `spec`, then `quality`. `conductReview` runs the reviewers and splits an overrunning quality batch in halves.
- `ReviewDiffs` builds the step diffs and the quality batches; `Skeptic` challenges findings in groups of `Budgets.skepticBatch` (`skeptic_batch`); `ReviewPoster` posts the comments; `FindingFixer` fixes or defers a finding, within `Budgets.reviewMaxRung` (`review_max_rung`).
- `review-fix`, `review-defer` and `review` are `Agent-Phase` values ([[workflow_phases]]).

## Why

- A skeptic per reviewer run keeps a wrong finding from costing a fixer run ([[workflow_decisions#W69: One skeptic per reviewer run|W69]]).
- One fixer per finding, and deferral instead of a halt, keep one hard finding from stopping the chain ([[workflow_decisions#W70: Review fixes are one fixer run each, and a finding it cannot fix is deferred|W70]]).
- Batches keep each reviewer's diff small enough to read ([[workflow_decisions#W56: The quality review runs in batches|W56]]).
