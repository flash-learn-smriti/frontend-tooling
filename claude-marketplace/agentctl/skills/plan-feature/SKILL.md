---
name: plan-feature
description: Turn specs/<topic>/requirements.md into a test-first task-chain plan — interrogate the user until nothing is ambiguous, lock every answer in a Decisions table, pin acceptance examples, explore the codebase, then write plan.md and the step files /run-chain executes. Planning only; writes no product code.
argument-hint: <topic>
disable-model-invocation: true
model: opus
effort: high
---

# Plan a feature into test-first task chains

Your only job is to **interrogate the user** and **divide the work**. You write markdown under
`specs/<topic>/` and nothing else. No product code, no `lib/**` or `test/**` edits, no commits.

Topic: `$ARGUMENTS`. If it's empty, ask for one. If `specs/<topic>/requirements.md` doesn't
exist, tell the user to run `just spec NAME=<topic> ISSUE=<n>` and fill it in, and stop.

`agent_docs/planning.md` is the canonical description of the spec format, the step
frontmatter, the `tdd` modes and the per-step loop. Read it now; don't restate it in the plan.

## Phase 1 — Grill (do not skip, do not rush)

Set **Status** in `requirements.md` to `Planning`. Read the requirement and every image in the
folder. Then attack it. Assume the requirement is incomplete and internally inconsistent until
proven otherwise — it usually is.

Ask about, at minimum:

- **Contradictions** — two lines of the requirement or a line and a wireframe that can't both
  be true. Quote both and make the user choose.
- **Unstated states** — empty, loading, error, offline, first-run, one-item, hundreds-of-items.
- **Breakpoints** — what changes between mobile and desktop, and what doesn't.
- **Deletions** — what existing behaviour, widget, route, string or table this replaces or
  kills. Removal is the most under-specified part of every redesign.
- **Boundaries** — which package owns each new thing, and what crosses a feature boundary.
- **Scope cuts** — what is explicitly *not* in this change.
- **Acceptance examples** — every functional requirement needs at least one Given/When/Then.
  Draft the missing ones yourself and have the user confirm or correct them; they become the
  test cases, so vagueness here becomes a wrong test later.

How to ask:

- **Lead with your recommendation** so the user answers by exception: "I'd do X because Y —
  object?" Batch related questions; don't drip one at a time.
- Use `AskUserQuestion` for genuine either/or choices; plain prose for anything that needs a
  real answer.
- **Push back.** If an answer conflicts with an earlier one, or with how the codebase works,
  say so and re-ask. Do not quietly reconcile it yourself.
- Keep going until you can write every step — and every test case — without guessing.
  Stopping early is the one failure mode that matters here: every ambiguity you leave becomes
  a wrong test, and a wrong test becomes a wrong implementation.

Write the confirmed acceptance examples into `requirements.md` (numbered `A1`, `A2`, …) and fill
the sections the user left empty with what you settled — it is the human-readable record.

## Phase 2 — Explore

Delegate recon to the built-in **`Explore`** agent — several in parallel for independent
questions. Ask concrete things: where a widget lives, how a feature registers its DI scope,
which packages import a symbol you plan to delete, what the reference implementation in
`packages/feature_deck/` does, what the existing tests for a bloc look like.

Read the root `AGENTS.md`, the package `AGENTS.md` of each package you'll touch, and only the
`agent_docs/*.md` the plan will cite. Record everything you learn in **Facts found while
planning** so no agent re-derives it.

## Phase 3 — Write the plan

`specs/<topic>/plan.md`:

- **Decisions** — a table `| # | Topic | Decision |`, rows `D1`, `D2`, …, one per answer you
  extracted. Mark decisions *you* made without the user with *(planner)* — they will audit those.
- **Facts found while planning** — what Phase 2 turned up, with `file:line`.
- **Chains** — `| Chain | Directory | What | Packages |`, then one line per step file.
- Any feature-wide rules (performance budgets, shared naming) the steps cite.

`specs/<topic>/chains/NN-slug/CC-SS-slug.md` — one per step, frontmatter exactly as in
`agent_docs/planning.md`, then `## Goal`, `## Do`, `## Don't`.

Designing a step:

- **One commit's worth for a Sonnet-class model with nothing but the file.** ≤ 12 **Do**
  bullets, roughly ≤ 300 changed lines; split otherwise. Prefer vertical slices a test can pin
  (use case + its repository method) over horizontal ones (all entities, then all DAOs).
- **Tests first, so design them first.** `tests:` lists every case, each named for the
  behaviour it proves and citing its acceptance example: `"emits empty when the deck has no
  cards (A4)"`. A case that can't fail against a stub (`"renders"`, `"works"`) is useless.
  Cover error and edge paths, not just the happy path.
- **`stubs:`** declares every new public symbol those tests touch, with exact signatures —
  it's the contract between the test-writer and the implementer.
- **`tdd`:** `strict` for logic, `behaviour` for UI (assert states, dispatched intents,
  breakpoint differences — never pixels), `none` only for pure deletion/move.
- **Do** is exhaustive: exports, DI registration, route entries, both `.arb` files, the version
  bump (first step of the chain touching each package). **Don't** names the specific wrong
  turns an implementer would otherwise take.
- **`verify:`** runnable commands scoped to the step (package tests, `dart analyze`).
- `workspace_red_ok: true` only when a step genuinely must break another package until a later
  step; the **last step of every chain** is `false`. Order chains so each is independently
  reviewable and ends green; removals usually go first.

## Phase 4 — Check the plan

1. Run `just plan-check TOPIC=<topic>` and fix every issue it reports until it passes.
2. Spawn the **`plan-critic`** agent on the topic. Fix every blocking finding (re-grill the user
   if a finding exposes a real ambiguity); weigh the minor ones. Re-run `just plan-check`.
3. Run `just progress TOPIC=<topic>` — Status becomes `Planned`, the Progress table lists every
   chain as Pending.

## Finish

Show the user the Decisions table and the chain breakdown, and call out explicitly:

- decisions you made on their behalf (*(planner)* rows);
- what the plan-critic flagged and what you changed;
- anything still unresolved and which step will hit it;
- where you disagree with the requirement as written.

Then hand off with the exact command: **`/run-chain <topic> 01`** — one chain per run. The plan
files are committed by the workflow's preflight on `feat/<topic>`. You don't run the plan
yourself.
