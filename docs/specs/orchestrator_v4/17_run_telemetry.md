---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: tuning
priority: P2
depends_on: []
---
# 17. Run notes that can be tuned from

Read `README.md` in this folder first, then `docs/workflow/workflow_reporting_and_docs.md`.

## What

Make the committed run record complete enough to answer "where did the tokens and the time
go" without reading transcripts or GitHub timelines, and fix five reporting bugs found while
auditing.

## Why

The audit had to rebuild most figures from commit timestamps and PR label timelines, because
the notes do not hold them:

- **Wall clock** in PR bodies and run notes is "this run": the last resume only. One chain
  reports 8 minutes and took 716.
- **Launches are folded.** The cost table has one row per step × phase × rung; a rung holds
  two sessions. Frontmatter `agent_runs` sums to 432 against 376 rows.
- **No token split.** Only a total per row; cache reads versus output cannot be told apart.
- **Gates** appear only when they fail. Passing runs, durations and workspace-suite time are
  invisible, though they are a third of active time.
- **Skeptic verdicts, arbiter verdicts and time spent halted** are not recorded.
- **A chain that never reaches wrap-up leaves no note at all**, and those are the chains most
  worth studying.

Bugs:

| Bug | Where |
| --- | --- |
| `max_rung` in the run-note frontmatter disagrees with the table (says 1 with a rung-2 row; 3 with rung-5 rows) | `chainRunNote` in `run_notes.dart` |
| A halt with an empty `where` produces a note named `halt-.md` and "Where: `_none_`" | `Repo.commit` builds `Halt(trailers['Step'] ?? …)`; the step is `''`, not null |
| "Lessons added" is empty in three PRs although the lesson-scribe ran | `appendLessons` drops entries whose `audience` is not in `lessonAudiences`, silently |
| A golden is listed twice in the PR body | `goldenLinks` in `run_chain.dart` |
| `agent:running` stays on a PR whose run died | nothing clears it; see spec 06 for the heartbeat |

## How it works

### The ledger is the source; add what is missing

Most data is already in the ledger (`agent` records carry usage by kind, turns, duration,
calls, context first and peak, tool counts; `gate` records carry seconds). Add:

- `{kind: 'run_start'}` and `{kind: 'run_end', exit}` around `ChainRun.run`, so active time is
  the sum of run spans and halted time is the gaps between them;
- `verdict` records for the arbiter (`kind: 'ruling', step, verdict`); the skeptic's come from
  spec 13 (add them here if 13 is not in yet);
- on every `gate` record: `packages_run` and `packages_cached` when the gate reports them
  (spec 15).

### The run note

`chainRunNote` (`run_notes.dart`) renders from the full ledger of the chain:

- Frontmatter: `tokens`, `tokens_input`, `tokens_output`, `tokens_cache_read`,
  `tokens_cache_write`, `agent_runs` (count of `agent` records), `active_minutes`,
  `halted_minutes`, `slept_minutes`, `gate_minutes`, `runs` (count of `run_start`), `halts`,
  `max_rung` (maximum `rung` over `pass` records), `deferred_findings`, `overrides`.
- **Launches** table: one row per `agent` record: key, role, model/effort, rung, attempt,
  subtype, turns, tokens, peak context, minutes.
- **Gates** table: per gate name: runs, failures, total minutes, longest run.
- **Review** table: findings raised, refuted, fixed, deferred, by stage.
- **Disputes**: step, ruling.
- The existing Failures table stays.

Update `docs/bases/costs.base` and `failures.base` if they read a renamed property; add the
new properties rather than renaming old ones.

### A note for unfinished chains

`reportHalt` cannot commit docs mid-step. Instead it writes the same note to
`<state>/<topic>/runs/chain-<NN>.md` and posts the Launches and Gates tables in the halt
comment (collapsed in a `<details>` block). Wrap-up still writes and commits the final note
under `docs/specs/<topic>/runs/`.

`feature-finish` copies any state-dir run note and ledger of a chain that has none under
`docs/specs/<topic>/runs/` into the worktree before deleting the state dir, and commits them
with the feature's final docs commit. No chain's data is lost when the state dir goes.

### PR body

- "Wall clock" becomes three figures: active, halted, slept, over all runs.
- The cost table gets a `tokens (in / out / cache)` column.

### Bug fixes

- `max_rung`: computed as above; one test with a rung-3 pass.
- Empty `where`: in `Repo.commit`, use the step when non-empty, else the phase, else
  `'commit'`; `failureNotes` falls back to `halt-<n>.md` when the slug is empty.
- Lessons: `appendLessons` logs and ledgers (`kind: 'lesson_dropped'`, reason) every entry it
  skips, and skips the scribe launch entirely when there is nothing to send (it already
  returns early; confirm with a test that no launch happens).
- Goldens: `goldenLinks` de-duplicates by path.

## Tests

- `run_notes_test.dart`:
  - a ledger with two `run_start`/`run_end` spans an hour apart: `active_minutes` is the sum
    of spans, `halted_minutes` the gap;
  - one row per `agent` record, including two sessions on the same rung;
  - gate table totals; token split sums to the total;
  - `max_rung` equals the highest passing rung.
- `run_chain_test.dart`:
  - a halt writes the state-dir note and the halt comment contains a `<details>` block;
  - a commit-scope halt has a non-empty `where`;
  - a dropped lesson entry produces a `lesson_dropped` record;
  - two snap commits touching the same PNG list it once.
- A test for `featureFinish` (`feature.dart`; add the file if none covers it): it copies an unfinished chain's note and ledger.

## Acceptance

- For one finished chain, every figure in the audit table of `README.md` in this folder
  (tokens by role, wall clock by phase, gate share) can be read from its run note alone.
- `just docs-check` clean with a generated note in place.

## Do

- Keep every existing frontmatter key and table column; add beside them.
- Keep notes generated from the ledger by pure functions (`run_notes.dart`), tested without
  git or GitHub.
- Update "Run notes" and "Cost reporting" in `workflow_reporting_and_docs.md`.

## Don't

- Don't put transcripts, briefs or prompt text in the committed notes.
- Don't compute time from commit timestamps; use the ledger's.
- Don't post the full ledger to GitHub; it goes to `runs/assets/` at wrap-up, as now.
- Don't make a reporting failure fatal: a note that cannot be written is logged and the run
  continues.
