---
title: The chain run
aliases:
  - chain run
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_roles_and_models]]"
  - "[[workflow_resumability]]"
  - "[[planning]]"
---
# The chain run

`just chain TOPIC=<topic> N=NN` → `agentctl run-chain <topic> <NN>`. One run is one chain. Part of the [[agentic_workflow]].

```mermaid
flowchart TD
    pre["<b>Preflight</b><br/>plan-check · acceptance check · branch · draft PR · rebuild state"]
    subgraph goals["for each goal"]
        subgraph steps["for each step"]
            s["red → green → snap? → polish → check"]
        end
        gg{"<b>goal gate</b><br/>test · lint · format · diff coverage ≥ 90 %"}
        fx1["fixer (ladder)"]
    end
    cg{"<b>chain gate</b><br/>goal gate over the whole chain diff"}
    bench["<b>bench</b><br/>report-only timings"]
    rev["<b>review</b><br/>spec → quality → skeptic"]
    fx2["fixes → chain gate again"]
    wrap["<b>wrap-up</b><br/>progress · lessons · PR body · mark ready"]
    you(["you review and merge"])

    pre --> s --> gg
    gg -- red --> fx1 --> gg
    gg -- green --> s
    gg -- "last goal green" --> cg --> bench --> rev --> fx2 --> wrap --> you
```

## Preflight

1. `plan-check` the topic.
2. **Stack check.** For `NN > 01`, the chain PR for `NN-1` must be ready (open, not draft) or merged. If it isn't, **stop** and print its URL.
3. Fetch and **restack** ([[workflow_git_and_github#Restack]]): merged chains are merged up, hand fixes on a lower chain are merged into the chains above it, and the PRs above a merged chain are retargeted; nothing is rebased or force-pushed. **A conflict, a squash-merged, closed or out-of-order lower chain halts the run**; agents never resolve conflicts. Then create `feat-<topic>--NN` from `origin/feat-<topic>--(NN-1)` while that chain is unmerged (else from `origin/feat-<topic>`), or switch to it if it exists. A chain that has already started gets no merge mid-run, only its PR retarget. Closes the sub-issue of every merged chain. If the restack changed agentctl's own code, agentctl exits with code 75 and `just chain` and `just feature-run` start it once more, so the new code runs the chain.
4. Open the draft chain PR if it doesn't exist yet, and label it `agent:running`.
5. **Reconstruct state from git trailers** (see [[workflow_resumability]]) and pick up at the first unfinished phase.

## Per step

```mermaid
stateDiagram-v2
    direction LR
    [*] --> red: tdd strict / behaviour
    [*] --> green: tdd none
    red --> green
    green --> snap: step declares goldens
    green --> polish
    snap --> polish
    polish --> check
    check --> check_fix: forbid match or tests changed since red
    check_fix --> check
    check --> [*]: Agent-Phase done
    green --> red_fix: arbiter rules the test wrong
    red_fix --> green
```

| Phase | Agent (ladder) | Gate | Commit (pushed) |
| --- | --- | --- | --- |
| **red** | `test-writer` writes the step's listed test cases plus stubs throwing `UnimplementedError('tdd-stub')` | `agentctl red`: tests compile, every planned case exists, ≥ 1 fails, stubs present | `Agent-Phase: red` |
| **green** | `implementer` makes them pass. It can't edit tests. A failed gate resumes its session with the result before escalating. | `agentctl green`: planned tests pass, tests unchanged since red (except `red-fix`), no stub left, the step's `verify` passes | `Agent-Phase: green` |
| **snap** (only steps with `goldens:`) | **none** (deterministic) | `agentctl snap`: renders the declared goldens, compares them once more (a stable render), and runs every other golden in the step's packages (none may have changed). **A failure halts**: whether a visual change is intended is your call. | `Agent-Phase: snap` |
| **polish** | none first: `agentctl polish` runs format + `dart fix`. Then `lint-fixer` (ladder) only if diagnostics remain. | `polish --verify`: analyze + boundaries clean, formatted, step packages' tests pass, test names and assertion counts unchanged, no new `// ignore:` | `Agent-Phase: polish` |
| **check** | **none** (deterministic); `fixer` (ladder) when it's red on a `forbid:` match, a missing case or tests changed since red. Files outside the step's packages or an undeclared golden PNG **halt**: a fix would commit outside the step or touch a golden. | `agentctl check`: every planned case exists by name (a name split into adjacent literals counts; a case the scan can't name — interpolated or group-prefixed — counts when a run of its file reports it, as at red); touched files ⊆ the step's `packages`; the step's `forbid:` patterns absent from the diff; only the declared goldens' PNGs changed; test files unchanged since red except `red-fix` commits | `Agent-Phase: check-fix` for a fix, then `<commit message from step file>` + `Agent-Phase: done` |

Rules for the phases:

- `tdd: none` steps skip red. They may only delete tests.
- `tdd: behaviour` (UI) steps test behaviour only in `tests:`. Pixels are pinned by the goldens in `goldens:`, which the test-writer writes in red (scenarios only, never images) and `snap` renders after green. `snap` runs before polish because polish runs every test in the step's packages, goldens included.

### Test disputes

The implementer returns `test_dispute` instead of working around a test it believes is wrong. The `arbiter` then rules, from the spec only, in this order of authority: Decisions > acceptance examples > step text.

```mermaid
flowchart TD
    d["implementer returns <b>test_dispute</b>"]
    a{"arbiter rules<br/>Decisions > acceptance examples > step text"}
    tw["<b>Test wrong</b><br/>test-writer fixes only what the ruling says<br/>commit Agent-Phase: red-fix"]
    im["<b>Implementer wrong</b><br/>green continues with the ruling attached"]
    sp["<b>Spec wrong</b><br/>orchestrator opens a spec-defect issue"]
    halt(["HALT"])
    green["green continues"]
    two{"second dispute<br/>in this step?"}

    d --> two
    two -- yes --> halt
    two -- no --> a
    a --> tw --> green
    a --> im --> green
    a --> sp --> halt
```

- **Spec wrong:** the issue holds what is wrong, quotes from the spec and the test, the ruling and the step link.
- **One dispute per step.** A second one halts.

## Goal gate

This runs after a goal's last step. `agentctl goal`: `just test` (all packages, about 5+ minutes), `just lint`, format check, and **diff coverage ≥ 90 %** of the goal's changed non-generated `lib/` lines.

- If it's red, the `fixer` works through the ladder, and then the gate runs again.
- If any gate fails reaching for pub.dev (the gate sandbox is offline, so that means stale
  dependency resolution, never the code), the orchestrator resolves dependencies and runs it
  once more before any agent; a second such failure halts.
- If it passes, the orchestrator ticks the goal in the chain PR and posts the running cost table.
- The commit carries `Agent-Phase: goal`.

## Chain gate, review and wrap-up

```mermaid
flowchart LR
    cg["chain gate"] --> bench["bench<br/>(no agent)"]
    bench --> s1["<b>Stage 1</b> spec compliance<br/>Sonnet · high · per step"]
    s1 --> s2["<b>Stage 2</b> code quality<br/>Sonnet · high"]
    s2 --> sk["<b>Skeptic</b><br/>Sonnet · one per finding"]
    sk -- "refuted" --> drop(["dropped"])
    sk -- "survives" --> post["inline PR comment"]
    post --> c{"kind?"}
    c -- correctness --> ms["red/green mini-step"]
    c -- convention --> fx["fixer"]
    ms --> cg2["chain gate again"]
    fx --> cg2
    cg2 --> wrap["wrap-up"]
```

1. **Chain gate** `agentctl chain`: the goal gate over the whole chain diff. Then **bench** (`agentctl bench`, no agent, report-only): every package's `benchmark/*_benchmark.dart`, one package at a time, median of 7 timed batches against the committed `benchmark/baseline.json`. The table goes into the chain PR and never fails anything. It's kept in the state dir, not committed, because a timing describes this machine, not the code.
2. **Stage 1, spec compliance (Sonnet, high effort, one reviewer per step).** Each reviewer gets its step file and that step's diff in the brief, and checks them against the Decisions and `requirements.md` examples the step cites. It catches drift and misses: blocking issues only, no style. `characterize` steps are skipped: their code predates the chain. A diff over 60,000 characters (generated files and lockfiles left out) goes in as a stat plus the command to read it. Each finished step review is saved, so a halted run resumes at the next step.
3. **Stage 2, code quality (Sonnet, high effort, once per chain, the chain diff in the brief).** Covers conventions (architecture, DI, l10n, design system, version bumps), test strength (vacuous assertions) and simplicity. It runs after stage 1's fixes. It's told to flag only real defects, not to hunt for gaps.
4. **Skeptic (Sonnet).** Each finding from either stage is attacked once. Only unrefuted findings survive, and they're posted as inline PR review comments.
5. **Fixes:**
   - **Correctness findings** get a red/green mini-step: the test-writer pins the bug with a failing test, then the implementer fixes it.
   - **Convention findings**, and correctness findings in a test file (a vacuous property, a weak generator: no new test can fail on them), go to the `fixer` directly.
   - Both use the ladder, followed by the chain gate again.
6. **Wrap-up:**
   - Update the Progress table in `requirements.md`.
   - Haiku appends lessons (see [[workflow_reporting_and_docs#Lessons log]]).
   - Write the run notes: the chain's cost and one note per failure, under `specs/<topic>/runs/` (see [[workflow_reporting_and_docs#Run notes]]).
   - Render the final chain PR body with the cost report.
   - Mark the PR ready, set label `agent:ready`, and tick the chain in the feature PR.
   - Once every chain's PR is ready or merged, mark the feature PR ready, move the card to In review and comment the drift report. `feature-run` does the same when it finds every chain ready and the feature PR still a draft (a last chain run by hand).
   - **The run ends. You review and merge.**
