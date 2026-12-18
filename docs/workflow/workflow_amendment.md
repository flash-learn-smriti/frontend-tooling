---
title: The plan amendment
aliases:
  - amendment
  - amend
  - plan-amender
  - spec amendment
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_disputes]]"
  - "[[workflow_phases]]"
  - "[[workflow_roles_and_models]]"
  - "[[workflow_git_and_github]]"
---
# The plan amendment

When the arbiter rules that a step's spec is wrong ([[workflow_disputes]]), the [[workflow_roles_and_models#plan-amender|plan-amender]] edits the step file instead of the run halting. The orchestrator checks the edit against fixed limits, commits it, and the step carries on with the ruling.

## When it runs

`SpecDisputes.amend` acts on every `spec_wrong` ruling, from three places:

- **green:** the implementer's dispute, ruled by the arbiter. After the amendment green continues with a red-fix when the step has a red ([[workflow_phases#amend]]), and without one when it has none (`tdd: none`, `refactor`).
- **red and check:** a `test_dispute` ended the red ladder's test-writer or the check ladder's fixer, and `GateDisputes.settle` got `spec_wrong` ([[workflow_disputes]]). After the amendment the gate runs again first, with no red-fix.

## Limits

- **one amendment per step.** A step with an `amend` commit already is not amended again; the second `spec_wrong` is refused.
- **scope-only exemption (`auto_amend_scope`).** With `budgets.auto_amend_scope: true` in `config.yaml` (the default), the one-per-step refusal moves after the proposal: an amendment that only widens `files:`, `tests:` (same files, every old case kept) or `removes:` of steps in the chain, with the body and every other key unchanged (`isScopeOnlyAmendment`, `PlanAmender.isScopeOnly`), is applied even when the step was amended before. It records an `amendment` ledger row and a log line, and the run note lists it under `## Amendments` for review at chain end. Any other second amendment still halts; with `auto_amend_scope: false` the old behaviour holds and none is proposed.
- **Paths:** the disputed step's file, or the file of a later step of the same chain.
- **Keys:** only the keys in `amendableKeys` may change (`tests`, `deps`, `files`, `passes_at_red`). Every other frontmatter key keeps its value.
- **Tests:** the `file:` list of `tests:` is unchanged; only `cases:` may change.
- **Deps:** in the disputed step `deps:` may only gain `add:` entries; a later step's may change freely.
- **Lists:** `files:` and `passes_at_red:` keep every old entry and may grow, and `files:` stays within the step-size cap.
- **Body:** the text above the first `##` heading and the list of `##` headings are unchanged.
- **Size:** all edits together change at most `amendLineLimit` lines.
- **plan-check:** it must pass after the edit; else the edit is reverted and the amendment refused.

The exact wording of each refusal is in the limits note.

## What it commits

- The edited step files only, as `Agent-Phase: amend`, with the plan-amender's summary as the commit body.
- If the disputed step gained `add:` entries in `deps:`, the orchestrator also runs the `pub add` and commits the pubspecs as a `deps` commit before the amend commit.
- An `amended`-labelled `spec-defect` issue links the commit ([[workflow_git_and_github]]), and the dispute's record in `disputes.json` gains an `amendment` with the commit and summary.

## Refusal

The amendment is refused when the step was already amended, the plan-amender says `cannot_amend` or returns no usable edit, an edit breaks a limit, `plan-check` fails after it, or its new deps can't be applied. The orchestrator then opens a `spec-defect` issue that says what was not amended and why, and halts. The halt is overridable and deferrable in red and check, and neither in green. What to do is in [[feature_runbook]].

## In the code

- `SpecDisputes.amend` decides and records; `PlanAmender.propose` asks the agent and `PlanAmender.apply` checks, commits and reverts.
- `amendmentIssues`, `amendableKeys` and `amendLineLimit` in `plan/domain/amendment_rules.dart`.
- `GreenPhase.run` (case `spec_wrong`) follows an accepted amendment with a red-fix.

## Why

- A wrong spec is cheaper to fix in place than to halt on, but an agent that rewrites its own spec without bounds could weaken it, so the limits keep the edit small and keep tests, outline and identity out of reach (limits).
- One per step stops a loop of disputes and amendments; the second is for a human.
