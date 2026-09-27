---
name: plan-feature
description: Turn a requirements.md into a task-chain plan — interrogate the requirement until nothing is ambiguous, lock every answer in a Decisions table, explore the codebase, then write specs/<topic>/README.md and the CC-SS sub-task files a chain-lead can execute. Planning only; writes no product code.
disable-model-invocation: true
model: opus
effort: high
---

# Plan a feature into task chains

Your only job is to **interrogate the user** and **divide the work**. You write markdown under
`specs/<topic>/` and nothing else. No product code, no `lib/**` edits, no commits beyond the
plan itself.

Start from `specs/<topic>/requirements.md` (and its wireframes). If the user hasn't named a
topic, ask for one before anything else.

## Phase 1 — Grill (do not skip, do not rush)

Read the requirement and every image in the folder. Then attack it. Assume the requirement is
incomplete and internally inconsistent until proven otherwise — it usually is.

Ask about, at minimum:

- **Contradictions** — two lines of the requirement or a line and a wireframe that can't both
  be true. Quote both and make the user choose.
- **Unstated states** — empty, loading, error, offline, first-run, one-item, hundreds-of-items.
- **Breakpoints** — what changes between mobile and desktop, and what doesn't.
- **Deletions** — what existing behaviour, widget, route, string or table this replaces or
  kills. Removal is the most under-specified part of every redesign.
- **Boundaries** — which package owns each new thing, and what crosses a feature boundary.
- **Scope cuts** — what is explicitly *not* in this change.

How to ask:

- **Lead with your recommendation** so the user answers by exception: "I'd do X because Y —
  object?" Batch related questions; don't drip one at a time.
- Use `AskUserQuestion` for genuine either/or choices; plain prose for anything that needs a
  real answer.
- **Push back.** If an answer conflicts with an earlier one, or with how the codebase works,
  say so and re-ask. Do not quietly reconcile it yourself.
- Keep going until you can write every sub-task without guessing. Stopping early is the one
  failure mode that matters here — every ambiguity you leave becomes a wrong implementation
  three steps into a chain.

## Phase 2 — Explore

Delegate recon to the **`explorer`** agent (`subagent_type: "explorer"`) — several in parallel
for independent questions. Ask it concrete things: where a widget lives, how a feature
registers its DI scope, which packages import a symbol you plan to delete, what the reference
implementation in `packages/feature_deck/` does.

Read `AGENTS.md` (root), the package `AGENTS.md` of each package you'll touch, and only the
`agent_docs/*.md` the plan will actually cite. Record everything you learn in **Facts found
while planning** so no implementer re-derives it.

## Phase 3 — Write the plan

Follow the format of the existing plans — read
`specs/redesign_deck_page/README.md` and one of its sub-task files before writing, and match
them. Do not restate their rules here or there; the README's "How to work this plan" section is
the canonical copy.

`specs/<topic>/README.md` carries:

- **Decisions** — a numbered table, one row per answer you extracted. Mark any decision *you*
  made without the user (they will want to audit those).
- **Facts found while planning** — what Phase 2 turned up.
- **How to work this plan** — chain order, `[<topic> CC-SS]` commit tag, the version-bump rule,
  the red/green rule, the coverage gate.
- **Chains** table (chain → directory → what → packages) and a per-file table.

Each chain is a directory `NN-slug/`; each sub-task a file `CC-SS-slug.md` with a header line
(chain, step N of M, green or may-stay-red, packages, decisions cited, files to read) and the
sections **Goal / Do / Don't / Verify / Commit**.

Sizing rules:

- A sub-task is one commit's worth of work for a Sonnet-class implementer with no context
  beyond the file. If you can't state its **Do** in a dozen bullets, split it.
- **Do** is exhaustive: exports, DI registration, route entries, both `.arb` files, and the
  tests to write. **Don't** names the specific wrong turns an implementer would otherwise take.
- **Verify** is a runnable command. **Commit** is the exact subject line, tag included.
- A sub-task may leave the tree red only if you say so in its file. The **last sub-task of
  every chain ends green** and runs the coverage gate.
- Order chains so each one is independently reviewable and mergeable.

Copy and adapt `check_coverage.sh` from an existing plan folder, with the new topic's tag.

## Finish

Show the user the Decisions table and the chain breakdown, and call out explicitly:

- decisions you made on their behalf;
- anything still unresolved and which sub-task will hit it;
- where you disagree with the requirement as written.

Then hand off: **`chain-lead`** executes a chain (it dispatches `subtask-implementer` per
sub-task, reviews, and commits). You don't run the plan yourself.
