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
    subgraph steps["for each step"]
        s["red → green → snap? → polish → check"]
    end
    cg{"<b>chain gate</b><br/>test · lint · format · diff coverage ≥ 90 %"}
    fx1["fixer (ladder)"]
    bench["<b>bench</b><br/>report-only timings"]
    rev["<b>review</b><br/>spec → quality → skeptic"]
    fx2["one fixer per finding (rung ≤ 2),<br/>else deferred → chain gate again"]
    wrap["<b>wrap-up</b><br/>progress · lessons · PR body · mark ready"]
    you(["you review and merge"])

    pre --> s -- "last step done" --> cg
    cg -- red --> fx1 --> cg
    cg -- green --> bench --> rev --> fx2 --> wrap --> you
```

## Preflight

1. `plan-check` the topic.
2. **Stack check.** For `NN > 01`, the chain PR for `NN-1` must be ready (open, not draft) or merged. If it isn't, **stop** and print its URL.
3. Fetch and **restack** ([[workflow_git_and_github#Restack]]): merged chains are merged up, hand fixes on a lower chain are merged into the chains above it, and the PRs above a merged chain are retargeted; nothing is rebased or force-pushed. **A conflict, a squash-merged, closed or out-of-order lower chain halts the run**; agents never resolve conflicts. Then create `feat-<topic>--NN` from `origin/feat-<topic>--(NN-1)` while that chain is unmerged (else from `origin/feat-<topic>`), or switch to it if it exists. A chain that has already started gets no merge mid-run, only its PR retarget. Closes the sub-issue of every merged chain. If the restack changed agentctl's own code, agentctl exits with code 75 and `just chain` and `just feature-run` start it once more, so the new code runs the chain.
4. Open the draft chain PR if it doesn't exist yet, and label it `agent:running`. Finding or opening the PR, posting a review, filing a spec-defect issue and marking the PR ready are **critical** GitHub writes: retried for `infra_retry_minutes`, then an infrastructure halt (exit 3). Everything else GitHub shows (body, labels, checklist, card) is display and never stops a run ([[workflow_resumability]]).
5. **Reconstruct state from git trailers** (see [[workflow_resumability]]) and pick up at the first unfinished phase.

## Per step

```mermaid
stateDiagram-v2
    direction LR
    [*] --> deps: step declares deps or version
    [*] --> red: tdd strict / behaviour
    [*] --> green: tdd none
    deps --> red
    deps --> green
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
| **deps** (only steps declaring `deps:` or `version:`) | **none** (deterministic): `pub remove`, then one `pub add` per package carrying the upgrades and adds, the new `version:`, `agentctl deps`; a solve failure restores the pubspecs and halts as a plan defect with a conflict report, an exhausted outage as the infra halt (neither overridable) | none | `build(<scope>): <id> deps and version`, `Agent-Phase: deps` |
| **red** | `test-writer` writes the step's listed test cases plus stubs throwing `UnimplementedError('tdd-stub')` (and, for `goldens:`, the package's `dart_test.yaml` with the `golden` tag) | `agentctl red`: tests compile, every planned case exists and fails (`already_passing` lists a case that passes unless the step names it in `passes_at_red:`), each failure is a stub or an assertion rather than a setup error (`wrong_reason`: missing mocktail fallback or stub, GetIt registration, localization delegate, theme extension, provider, pending timer; an error no pattern knows is accepted and listed as `unclassified`), stubs present, every golden's package declares the `golden` tag (`golden_setup`). `red --fix` and `characterize` judge neither | `Agent-Phase: red` |
| **green** | `implementer` makes them pass. It can't edit tests. A failed gate starts a fresh session with the result and the work so far, twice per rung, before escalating. | `agentctl green`: planned tests pass, tests unchanged since red (except `red-fix`), no stub left, the step's `verify` passes | `Agent-Phase: green` |
| **snap** (only steps with `goldens:`) | **none** (deterministic) | `agentctl snap`: renders the declared goldens, compares them once more (a stable render), and runs every other golden in the step's packages (none may have changed). **A failure halts**: whether a visual change is intended is your call. | `Agent-Phase: snap` |
| **polish** | none first: `agentctl polish --then-verify` runs format + `dart fix`, and when nothing is left to fix goes straight on to the verify checks in the same invocation. Then `lint-fixer` (ladder) only if diagnostics remain, and the separate `polish --verify` after it. | `polish --verify`: analyze + boundaries clean, formatted, step packages' tests pass, test names and assertion counts unchanged, no new `// ignore:` | `Agent-Phase: polish` |
| **check** | **none** (deterministic); `fixer` (ladder) when it's red on a `forbid:` match, a missing case or tests changed since red. Files outside the step's packages or an undeclared golden PNG **halt**: a fix would commit outside the step or touch a golden. | `agentctl check`: every planned case exists by name (a name split into adjacent literals counts; a case the scan can't name — interpolated or group-prefixed — counts when a run of its file reports it, as at red); touched files ⊆ the step's `packages`, judged on **what the step's agents changed** (the paths of the step's commits that are not `Agent-Phase: human`, uncommitted tracked changes, untracked files under `packages/` or `apps/`; protected paths and the sandbox's placeholder files are not the step's, [[workflow_decisions#W65: Gates judge the agents' work; a human may overrule one verdict once|W65]]); touched hand-written `lib/` files ⊆ the step's `files:` when it lists any (a fixer case); the step's `forbid:` patterns absent from the lines added to the step packages' `lib/` (`forbid_tests:`: from `test/` too); only the declared goldens' PNGs changed; test files unchanged since red except `red-fix` commits | `Agent-Phase: check-fix` for a fix, then `<commit message from step file>` + `Agent-Phase: done` |

Rules for the phases:

- A **phase commit** restores tracked out-of-scope files that are drift from a tool (generated files, `docs/bases/`, `docs/.obsidian/`, `coverage/`) with `git checkout`, logs each and records `{kind: reverted}`; any other out-of-scope change, or an untracked one, still halts.
- **A halt names what the last agent said** (`summary` and `notes`, under "What the last agent reported") beside the gate's JSON, and a gate-verdict halt can be overruled once by a human: `just OVERRIDE=<unit> REASON="…" chain …` ([[workflow_resumability]]).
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
    sp["<b>Spec wrong</b><br/>plan-amender amends the step, or a spec-defect issue and a halt"]
    halt(["HALT"])
    green["green continues"]
    two{"over<br/>disputes_per_step<br/>in this step?"}

    d --> two
    two -- yes --> halt
    two -- no --> a
    a --> tw --> green
    a --> im --> green
    a --> sp --> halt
```

- **Spec wrong:** the plan-amender amends the step, or the orchestrator opens a spec-defect issue and halts. The issue holds what is wrong, quotes from the spec and the test, the ruling and the step link.
- **The arbiter sees the failure.** Before it launches, the orchestrator runs `agentctl t` on the disputed test (the step's test files when the dispute names none) and puts the verdict in the brief under "What the disputed test does now". The arbiter cannot run tests.
- **Two disputes per step** (`disputes_per_step` in `config.yaml`, [[workflow_decisions#W66: The red gate rejects tests that pass or fail on their setup|W66]]). A third one halts.

## Chain gate, review and wrap-up

```mermaid
flowchart LR
    cg["chain gate"] --> bench["bench<br/>(no agent)"]
    bench --> s1["<b>Stage 1</b> spec compliance<br/>Sonnet · high · per step"]
    s1 --> s2["<b>Stage 2</b> code quality<br/>Sonnet · high"]
    s2 --> sk["<b>Skeptic</b><br/>Sonnet · one per reviewer run"]
    sk -- "refuted" --> drop(["dropped"])
    sk -- "survives" --> post["inline PR comment"]
    post --> fx["<b>fixer</b>, one per finding<br/>ladder up to rung 2"]
    fx -- "quick gate green" --> fixed["review-fix commit"]
    fx -- "still red at rung 2" --> def["discard its work<br/>review-defer commit<br/>reply on the PR comment"]
    fixed --> cg2["chain gate again<br/>(only if a fix was committed)"]
    def --> cg2
    cg2 --> wrap["wrap-up<br/>Deferred findings table"]
```

1. **Chain gate** `agentctl chain-gate`: the only workspace gate ([[workflow_decisions#W57: Format 1 and the old workflow are retired|W57]]). every package's tests (each package once, with coverage collected in the same run for the packages the chain touched), `just lint`, format check, the docs check, and **diff coverage ≥ 90 %** of the chain's changed non-generated `lib/` lines. Red only in tests, it gets one `fixer` per failing package, told that package's failing tests; anything still red goes to a workspace-wide `fixer` on the ladder. If it fails reaching for pub.dev (the gate sandbox is offline, so that means stale dependency resolution, never the code), the orchestrator resolves dependencies and runs it once more before any agent; a second such failure halts. **The first run of a chain tests every package** (`--no-cache`); a re-run (after a fixer, after a review fix, after a halt) skips a package whose inputs (its files, those of the workspace packages it depends on, the lockfile, lint config, app fonts and agentctl's config) are byte for byte what they were when it last passed ([[workflow_decisions#W71: The chain gate tests each package once and skips a package whose inputs did not change|W71]]). Only passes are cached, per chain, in the state dir; lint, format and docs always run. The verdict lists `cached` and `packages_run`, and the ledger's gate record has both counts. The commit carries `Agent-Phase: chain-gate`. Then **bench** (`agentctl bench`, no agent, report-only): every package's `benchmark/*_benchmark.dart`, one package at a time, median of 7 timed batches against the committed `benchmark/baseline.json`. The table goes into the chain PR and never fails anything. It's kept in the state dir, not committed, because a timing describes this machine, not the code.
2. **Stage 1, spec compliance (Sonnet, high effort, one reviewer per step).** Each reviewer gets its step file and that step's diff in the brief, and checks them against the Decisions and `requirements.md` examples the step cites. It catches drift and misses: blocking issues only, no style. `characterize` steps are skipped: their code predates the chain. A diff over 60,000 characters (generated files and lockfiles left out) goes in as a stat plus the command to read it. Each finished step review is saved, so a halted run resumes at the next step.
3. **Stage 2, code quality (Sonnet, high effort, the chain diff in batches of at most 40,000 characters, one reviewer per batch, whole packages where they fit; [[workflow_decisions#W56: The quality review runs in batches|W56]]).** Covers conventions (architecture, DI, l10n, design system), test strength (vacuous assertions) and simplicity. It runs after stage 1's fixes. It's told to flag only real defects, not to hunt for gaps.
4. **Skeptic (Sonnet, medium effort, one per reviewer run; [[workflow_decisions#W69: One skeptic per reviewer run|W69]]).** All findings of one reviewer run (a step's spec review, or a quality batch) go to a single fresh skeptic session with that run's diff, and it returns a verdict per finding id; a run of more than `skeptic_batch` (8) findings is split in order. A finding with no verdict goes to one more skeptic, and if that returns none either it survives. Each verdict is recorded in the ledger (`kind: verdict`). Only unrefuted findings survive, and they're posted as inline PR review comments.
5. **Fixes ([[workflow_decisions#W70: Review fixes are one fixer run each, and a finding it cannot fix is deferred|W70]]):** every confirmed finding gets **one `fixer` run**, never a pin-then-fix pair, on the ladder up to rung `review_max_rung` (2) and with no diagnosis. Each finding is its own run: a failure is attributed to it, and one bad finding does not discard the others' fixes.
   - The gate is `quick <topic> --since=<head>`: the changed packages analyze clean and pass, and no test is removed or weakened. A **correctness or spec** finding in `lib/` adds `--require-new-test=<package>`: the fix fails with "no test was added for the fix" unless the package gained a test declaration, and the brief says to add a test that fails without the fix.
   - A finding may list `remove_tests` (test names as declared, or test file paths) when deleting or renaming them *is* the fix. The orchestrator writes them to a JSON file in the state dir and passes it as `--allow-removed=<file>`; the gate ignores exactly those removals and the assertions they took. Only a skeptic-confirmed finding can supply the list. The skeptic sees the field, so a wrong one is refuted with the finding.
   - **A finding the fixer cannot fix by rung 2 is deferred, not a halt.** That covers a spent ladder at the cap, a gate that failed the same way `stuck_after` times, two disputes in a row, and a step too big. The orchestrator discards the attempt (`git restore` and `git clean -fd`, only under `packages`, `apps` and `pubspec.lock`; never `-x`, so ignored build output and the env files survive), commits an empty `review-defer` commit (so a re-run on any machine does not retry it), records `{kind: deferred, id, reason}` in the ledger, replies on the finding's inline PR comment ("**Not fixed by the agent** — <reason>. Left for the reviewer."), and carries on with the next finding. A halt that is not the ladder giving up (a protected path, a secret, a golden outside snap, the infrastructure, the chain token budget, a gate that cannot run) still halts.
   - A finding with a `review-fix`, `review-defer` or `human` commit is skipped on a re-run.
   - The chain gate runs again after the review only if at least one fix, or a hand fix, was committed.
6. **Wrap-up:**
   - Update the Progress table in `requirements.md`.
   - Haiku appends lessons (see [[workflow_reporting_and_docs#Lessons log]]).
   - Write the run notes: the chain's cost and one note per failure, under `specs/<topic>/runs/` (see [[workflow_reporting_and_docs#Run notes]]).
   - Render the final chain PR body with the cost report and, when the review deferred anything, a **Deferred findings** table (id, title, file, reason).
   - Mark the PR ready, set label `agent:ready` (plus `agent:deferred` when the table is not empty), and tick the chain in the feature PR.
   - Once every chain's PR is ready or merged, mark the feature PR ready, move the card to In review and comment the drift report. `feature-run` does the same when it finds every chain ready and the feature PR still a draft (a last chain run by hand).
   - **The run ends. You review and merge.**
