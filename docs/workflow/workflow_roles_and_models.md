---
title: Roles and models
aliases:
  - roles
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_ladder]]"
  - "[[workflow_phases]]"
  - "[[workflow_tdd_modes]]"
  - "[[workflow_enforcement]]"
  - "[[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4|W31]]"
---
# Roles and models

Which agent does what, on which model, and, in [[workflow_ladder]], how a failing phase escalates. Part of the [[agentic_workflow]]; requirement 3 (cost) drives every choice here. A role is one kind of `claude -p` session the orchestrator launches: it has a prompt under `tool/agentctl/prompts/`, a model, tools, a write scope and a structured result it must return. The orchestrator reads only that result, then runs the phase's gate.

Every role's prompt sits on `prompts/_base.md` when `budgets.system_prompt` is `replace` (the headless-worker rules: trust the brief, keep tool output short, no git writes); with the default `append` the prompt is added to Claude Code's own.

| Role | Model | Effort |
| --- | --- | --- |
| `test-writer` | ladder | ladder |
| `implementer` | ladder | ladder |
| `lint-fixer` | ladder | ladder |
| `fixer` | ladder | ladder |
| `arbiter` | Sonnet | high |
| `diagnostician` | Opus | high |
| `plan-amender` | Opus | medium |
| `spec-reviewer` | Sonnet | high |
| `quality-reviewer` | Sonnet | high |
| `skeptic` | Sonnet | medium |
| `scribe` | Haiku | low |
| `lesson-scribe` | Haiku | low |
| `planner` | Opus | high |

The four ladder roles take the model and effort of the [[workflow_ladder#Rungs|rung]] they run on. The write scope of each role is enforced by `pre_edit.sh` and `pre_bash.sh` ([[workflow_enforcement]]); the roles that write nothing get no edit tools, are refused every edit, and the sandbox denies them writes anywhere in the worktree. All of them but the `plan-amender` may also run only reading commands (`git` reads, `cat`, `grep`, `find`, `ls` and similar), no redirection into files.

## test-writer

Writes the step's tests under `*/test/**`, the stub signatures in `*/lib/**` and, for a `goldens:` step, the package's `dart_test.yaml` that declares the `golden` tag. In [[workflow_phases#red-fix|red-fix]] it writes test files only. Runs in [[workflow_phases#red|red]] and red-fix, starting at its own rung ([[workflow_ladder#Start rungs]]). Result: `status` (`done`, `test_dispute` or `blocked`), `summary`, `notes`.

## implementer

Writes `*/lib/**` and `.arb` files in the step's packages, never a pubspec ([[workflow_dependencies#The pubspec guard]]). It edits no test: a test it believes wrong is a dispute, not an edit. Under `tdd: refactor` it may edit, move and split tests ([[workflow_tdd_modes#refactor]]). Runs in [[workflow_phases#green|green]]. Result: the same `status`, `summary` and `notes`, plus a `dispute` (`test_file`, `case`, `claim`, `spec_quote`) when the status is `test_dispute`.

## lint-fixer

Writes what the implementer may, plus tests; the `polish --verify` snapshot rejects any change in their meaning. Runs in [[workflow_phases#polish|polish]], only if `dart fix` leaves diagnostics. Result: `status`, `summary`, `notes`.

## fixer

Writes what the implementer may, and may add or strengthen tests but never weaken or delete them; its gates reject that. Runs for a red [[workflow_phases#check-fix|check]], a red chain gate, and once for every confirmed review finding (on the ladder up to a low rung, see [[workflow_review#Fixes]]). Result: `status`, `summary`, `notes`.

## arbiter

Read-only. Rules on a dispute from the spec alone, in the order of authority in [[workflow_disputes#Test disputes]]; one per dispute. Result: `verdict` (`test_wrong`, `implementer_wrong`, `spec_wrong`, or `defer`, polish gate only), `authority`, `reasoning`, `instructions`, and for `defer` the `rule`, `file` and `reason`. The orchestrator code is the `Arbiter` class.

## diagnostician

Read-only Opus. Runs when the climb reaches a role's last rung with failures to diagnose, and returns the reviewer's notes that the last rung gets ([[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4|W31]]). Result: `notes`.

## plan-amender

Opus, medium effort, refused every edit. After the arbiter rules the spec wrong it proposes the fix to the step file as a list of `edits` (`path`, `content`), or says `cannot_amend` (`status` is `amended` or `cannot_amend`, with a `summary`); the orchestrator applies and commits it in [[workflow_phases#amend|amend]]. The orchestrator code is the `PlanAmender` class.

## spec-reviewer

Read-only. Review stage 1: one per step, with the step's diff in its brief ([[workflow_chain_run]]). Result: `findings`, each with `title`, `file`, `line`, `category` (`correctness`, `spec`, `convention` or `tests`), `package`, `body`, `spec_ref`, `rule` (a `smriti/<id>` or `judgment`) and optionally `remove_tests`.

## quality-reviewer

Read-only. Review stage 2: one run per batch of the chain's diff, not one per chain ([[workflow_chain_run]]). Same result as the spec-reviewer.

## skeptic

Read-only. Tries to refute the findings of one reviewer run; a long run is split in batches, see [[workflow_review#Skeptic]]. Result: `verdicts`, one per finding id with `refuted` and `reasoning`.

## scribe

Haiku with no tools; returns text only. Writes the PR narrative at wrap-up, and merges a lessons file that is past its cap. Result: `text`.

## lesson-scribe

Haiku with no tools; returns text only. Turns the chain's disputes, rulings, phases that climbed the ladder and confirmed findings into lessons entries at wrap-up ([[workflow_reporting_and_docs#Lessons log]]). Result: `entries`, each with an `audience` (`planner`, `test-writer`, `implementer` or `reviewer`), a `tag`, `what_went_wrong` and a `rule`.

## planner

Opus, high effort; the `/plan-feature` skill, not an orchestrator role and absent from `roles.dart`. Interactive, with you, and not part of the run. Writes `docs/specs/<topic>/**` only.

## Who runs where

```mermaid
flowchart LR
    subgraph attended["you are present"]
        planner["planner<br/>Opus · high"]
    end
    subgraph write["write code (ladder)"]
        tw["test-writer"]
        im["implementer"]
        lf["lint-fixer"]
        fx["fixer"]
    end
    subgraph read["read-only judgement"]
        ar["arbiter · Sonnet"]
        dg["diagnostician · Opus"]
        pa["plan-amender · Opus"]
        sr["spec-reviewer · Sonnet"]
        qr["quality-reviewer · Sonnet"]
        sk["skeptic · Sonnet"]
    end
    subgraph cheap["text only"]
        sc["scribe · Haiku"]
        ls["lesson-scribe · Haiku"]
    end
    subgraph code["no model at all"]
        gates["gates · snap · check · bench"]
    end
```

## In the code

- `roles` in `agents/domain/roles.dart` defines every role above but the `planner`: model, effort, tools, `maxTurns`, write access and result schema. `basePromptFile` is `prompts/_base.md`.
- `Arbiter.diagnose` launches the diagnostician; `WrapUp.narrative` the PR narrative; `Lessons.appendLessons` the lesson-scribe; `Lessons.capLessons` the scribe's merge of a lessons file past its cap.
- `hooks/pre_edit.sh` (`AGENT_ROLE`, `AGENT_PHASE`, `AGENT_TDD`) and `hooks/pre_bash.sh` hold the write scopes and the read-only limits; `Role.writes` decides the edit tools and the sandbox's worktree write deny (`agentSettings`).

## Why

- Cost drives the split: only the roles that write code climb the ladder, and the judging and text roles stay on a fixed model ([[workflow_decisions#W31: Rung 5 gets an Opus diagnosis of rungs 1–4|W31]]).

