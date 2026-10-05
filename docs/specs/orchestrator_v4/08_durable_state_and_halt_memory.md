---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: resumability
priority: P0
depends_on: []
---
# 08. State files that survive a crash, and a halt that is not paid for twice

Read `README.md` in this folder first, then `docs/workflow/workflow_resumability.md`.

## What

1. Atomic writes for every state file, and readers that tolerate a damaged one.
2. The ledger records a launch before it starts, so a killed run still counts.
3. A halted chain re-run with nothing changed stops at once, for free.
4. An interrupted session is resumed only while its prompt cache is still warm.

## Why

- State files are written with `writeAsStringSync` (`InProgress.save`, the review state in
  `ChainRun.runReview`, `_saveDisputes`, `runBench`). A kill mid-write leaves a truncated file.
  `InProgress.load` tolerates that; `ReviewState.fromJson`, `_disputes` and `Ledger.read` do
  not: every later run crashes on `jsonDecode` until someone deletes the file by hand.
- `ChainRun.runAgent` appends the ledger record **after** the run. Kill the orchestrator
  mid-agent and those tokens are never counted against `phase_tokens` or the chain budget.
- `reportHalt` clears `current.json`. Re-running a halted chain without a fix starts the unit
  again from rung 1. PR #197 re-climbed a ladder after a resume; PRs #179, #197, #215 and #235
  each show a resume that halted again within 5 s to 3 min. On a five-rung ladder that is up
  to 3M tokens for an outcome already known.
- After an interrupt, `climb` always resumes the old session. W52 established that a resumed
  session with a cold cache re-pays the whole conversation.

## How it works

### Atomic, tolerant state

New `lib/src/orchestrator/state_file.dart`:

- `writeAtomic(path, text)`: write `<path>.tmp`, flush, rename over `path`.
- `T? readJson<T>(path, T Function(Map<String, Object?>) parse, {Log? log})`: returns null when
  the file is missing; on `FormatException` or a cast error, renames the file to
  `<path>.corrupt-<timestamp>`, logs one line, and returns null.

Use them for `current.json`, the review state, `disputes.json`, the bench file, the settings
files, briefs, the compile stamp, and the new files below. A lost review state means that
review stage runs again: acceptable.

`Ledger.read` skips a line that does not decode and counts it; `Ledger.append` is unchanged
(append with flush is already safe to within one line).

### Launch records

Before `runner.run`, `ChainRun.runAgent` appends
`{kind: 'launch', key, role, rung, attempt, session}`.

At the start of every run, `ChainRun.reconcileLedger()`: for each `launch` with no `agent`
record of the same session, if the transcript `paths.log(session)` exists, feed it through
`StreamParser` and append an `agent` record with subtype `interrupted` and the usage it
streamed. `_spent` and `ledger.usage` then include it.

### Halt memory

`reportHalt` (non-infra halts only) writes `<state>/halt-<chain>.json`:

```json
{"key": "02-04/green", "where": "…", "reason": "…", "head": "<sha>",
 "tree": "<sha256 of `git status --porcelain=v1 -z`>",
 "plan": "<sha256 of the step file, or of the chain dir for chain-level units>",
 "report": "<the rendered halt report>"}
```

In `preflight`, before `repo.fetch()` and before any GitHub call:

- no file: continue;
- `head`, `tree` and `plan` all equal the current values and `--retry` was not passed: print
  the stored report and `nothing changed since this halt; fix it, or re-run with RETRY=1`,
  return exit 1. No tokens, no GitHub calls;
- anything differs, or `--retry`: delete the file and continue.

`just chain` and `just feature-run` accept `RETRY=1` and pass `--retry`.

A unit that halted after exhausting its ladder and is retried with `--retry` starts at the
ladder's **last** rung with one attempt, not at rung 1: the lower rungs already failed on this
exact tree. Store `exhausted: true` in the halt file for this.

### Warm-cache resume

- `InProgress` gains `savedAt` (ISO time), refreshed whenever the status heartbeat of spec 06
  writes (or at each save if spec 06 is not in yet).
- `Budgets.resumeWithinMinutes` (`resume_within_minutes: 5`).
- In `climb` and `runFixed`: resume the recorded session only if `now - savedAt` is within the
  limit. Otherwise start a fresh session at the same rung and attempt number, with the
  "an earlier session was stopped; its changes are in the worktree" prefix and `workSoFar`.

## Tests

- New `state_file_test.dart`: a truncated JSON file is quarantined and read as absent; an
  interrupted write (leave only `.tmp`) leaves the old content readable.
- `orchestrator_units_test.dart`: `Ledger.read` skips a half-written last line.
- `run_chain_test.dart`:
  - a corrupt review state file: the run redoes that review instead of crashing;
  - a `launch` record with a transcript and no `agent` record: after `reconcileLedger`,
    `ledger.usage.total` includes the transcript's usage and the phase budget counts it;
  - halt, then run again unchanged: the fake runner and the fake GitHub record **zero** calls
    and the exit is 1;
  - halt, add a commit, run again: the halt file is gone and the unit's gate runs;
  - halt on ladder exhaustion, re-run with `retry: true`: exactly one launch, at the last rung;
  - a `current.json` 2 minutes old resumes its session; one 20 minutes old starts a new
    session id at the same rung.

## Acceptance

- `grep -rn "writeAsStringSync" tool/agentctl/lib/src/orchestrator` shows only `Ledger.append`,
  `state_file.dart`, and writes into the worktree (`ws.write`).
- Deleting half of any file under `~/.local/state/agentctl/<topic>/` never prevents
  `just chain` from starting.

## Do

- Keep git trailers the only source of truth for what is done. Everything here is
  machine-local convenience and must be safe to delete.
- Print, on the "nothing changed" exit, the same human instructions the halt report carries.
- Update the interruption table in `workflow_resumability.md`.

## Don't

- Don't apply halt memory to infra halts (spec 07) or to `GateError`s from preflight.
- Don't compare timestamps to decide whether the tree changed; compare the hashes.
- Don't delete quarantined files automatically.
- Don't count an `interrupted` run toward `budgets.overruns`.
