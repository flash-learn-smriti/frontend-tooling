---
title: Phases
aliases:
  - phases
  - phase commits
  - Agent-Phase
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_gates]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_resumability]]"
---
# Phases

A step's phases, in order: `deps`, `red`, `green`, `snap`, `polish` and `check`, then `done`. Each phase ends in a pushed commit carrying an `Agent-Phase` trailer ([[workflow_resumability]]), and a gate ([[workflow_gates]]) decides whether the phase may end. A chain adds phases of its own around its steps, and a human's hand fix is a phase too. The orchestrator runs the phases of [[workflow_chain_run]]; a step skips the phases that do not apply to it.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> deps: step declares deps or version
    [*] --> red: tdd strict / behaviour / characterize
    [*] --> green: tdd none / refactor
    deps --> red
    deps --> green
    red --> green
    red --> polish: characterize skips green
    green --> snap: step declares goldens
    green --> polish
    snap --> polish
    polish --> check
    check --> check_fix: red on a finding the fixer may fix
    check_fix --> [*]: Agent-Phase done
    check --> [*]: Agent-Phase done
    green --> amend: arbiter rules the spec wrong
    amend --> red_fix: the step has a red
    amend --> green: tdd none / refactor
    green --> red_fix: arbiter rules the test wrong
    red_fix --> green
```

## deps

Runs first, only for a step that declares `deps:` or `version:`. No agent acts. No gate. What it runs is in [[workflow_dependencies#The deps phase]]. A solve failure halts as a plan defect and an exhausted outage as the infrastructure halt, neither overridable ([[workflow_resumability]]). Commit `build(<scope>): <id> deps and version`, `Agent-Phase: deps`.

## red

Runs for every `tdd` mode except `none` and `refactor`. The [[workflow_roles_and_models#test-writer|test-writer]] writes the step's listed test cases plus stubs throwing `UnimplementedError('tdd-stub')` (and, for `goldens:`, the package's `dart_test.yaml` with the `golden` tag). Gate: [[workflow_gates#red|red]]. Commit `Agent-Phase: red`.

## red-fix

Runs inside green, after the arbiter rules a pinned test wrong, or after an `amend` of a step that has a red. The [[workflow_roles_and_models#test-writer|test-writer]] changes only what the ruling says, only in test files. Gate: `red --fix` ([[workflow_gates#red|red]]). Commit `Agent-Phase: red-fix`; the later green gate accepts the changed tests.

## green

Runs unless the step is `tdd: characterize`. The [[workflow_roles_and_models#implementer|implementer]] makes the pinned tests pass; tests are frozen except under [[workflow_tdd_modes#refactor|tdd: refactor]]. A failed gate starts a fresh session with the result and the work so far, then climbs ([[workflow_ladder#Attempts]]). A test the implementer believes wrong is a dispute for the arbiter ([[workflow_disputes#Test disputes]]). Gate: [[workflow_gates#green|green]]. Commit `Agent-Phase: green`.

## amend

Runs inside green when the arbiter rules the spec wrong: the [[workflow_roles_and_models#plan-amender|plan-amender]] amends the step file and commits only the files the amendment names. No gate; `plan-check` must pass after it, else the amendment is refused. Commit `Agent-Phase: amend`. A red-fix follows when the step has a red, then green resumes with the ruling attached; a human-fixed or amended step has its next gate run first.

## snap

Runs only for a step with `goldens:`. No agent acts. It runs before polish because polish runs every test in the step's packages, goldens included. Gate: [[workflow_gates#snap|snap]]. Commit `Agent-Phase: snap`.

## polish

Runs for every step. No agent acts first: `agentctl polish --then-verify` runs format and `dart fix`, and when nothing is left to fix goes straight on to the verify checks in the same invocation. The [[workflow_roles_and_models#lint-fixer|lint-fixer]] acts only if diagnostics remain, and the separate `polish --verify` follows it. Gate: [[workflow_gates#polish|polish]]. Commit `Agent-Phase: polish`.

## check

Runs for every step. No agent acts first; the [[workflow_roles_and_models#fixer|fixer]] acts when the gate is red on a finding an agent may fix, and the rest halt (which is which: [[workflow_gates#check]]). Gate: [[workflow_gates#check|check]].

## check-fix

The [[workflow_roles_and_models#fixer|fixer]]'s commit after a red check, made once the check gate passes on its work: `Agent-Phase: check-fix`. The `done` commit follows at once.

## done

The commit after a green check (or after `check-fix`), with the commit message from the step file and `Agent-Phase: done`. A step with this commit is finished and never run again.

## Chain phases

Phases of the chain, not of a step. None carries an `Agent-Step` trailer.

- `plan`: the commits that publish a plan (`feature-start`, `publish-plan`). No agent, no gate.
- `start`: the empty commit that begins a chain, because GitHub will not open a PR without one. No agent, no gate.
- `chain-gate`: after the last step. The [[workflow_roles_and_models#fixer|fixer]] acts when it is red. Gate: [[workflow_gates#chain gate]]. Commit `Agent-Phase: chain-gate`.
- `review`: one commit per review stage, after the stage's fixes, the chain gate run again first if a fix was committed. Reviewers and a skeptic act; the stages are in [[workflow_chain_run]]. Commit `Agent-Phase: review`.
- `review-fix`: one [[workflow_roles_and_models#fixer|fixer]] run for one confirmed finding, or for a batch of clone findings sharing a file pair (one commit, `Agent-Finding: C-1, C-2`). Gate: [[workflow_gates#quick]]. Commit `Agent-Phase: review-fix`.
- `review-defer`: an empty commit for a finding (or a clone batch, ids joined in `Agent-Finding`) the fixer could not fix, so a re-run does not retry it. No agent. Commit `Agent-Phase: review-defer`.
- `wrapup`: the last commit of the run; progress, lessons and the PR body are written ([[workflow_chain_run]]). Commit `Agent-Phase: wrapup`.

## human

A hand fix after a halt, or a hand-made merge: `Agent-Phase: human`. No agent acts. The orchestrator runs that phase's gate again and continues ([[workflow_resumability]]).

## Phase commits

A phase commit restores tracked out-of-scope files that are drift from a tool (generated files, `docs/bases/`, `docs/.obsidian/`, `coverage/`) with `git checkout`, logs each and records `{kind: reverted}`. Any other out-of-scope change, or an untracked one, still halts.

The `tdd` mode changes which phases a step has, who may edit tests and what halts: [[workflow_tdd_modes]].

## In the code

- `phases` in `workspace/domain/trailers.dart` lists the `Agent-Phase` values; `goal` and `review-pin` appear only in the history of older chains.
- A phase is a `Phase` (`chain/domain/phase.dart`) with `appliesTo`, `isDone` and `run`; `StepPipeline` runs them by `order`. `hasRed` (`chain/presentation/run/run_access.dart`) and `GreenPhase.appliesTo` decide the red and green skips.
- `GreenPhase.redFix` writes the red-fix commit; `PlanAmender.apply` writes the amend commit.

## Why

- The phase boundary is the unit of resumption: state is rebuilt from the trailers ([[workflow_resumability]]).
