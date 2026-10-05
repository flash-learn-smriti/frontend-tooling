---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: brittleness
priority: P0
depends_on: []
---
# 07. Infrastructure failures are retried, GitHub display never stops a run, and every exit is a halt report

Read `README.md` in this folder first, then `docs/workflow/workflow_resumability.md`.

## What

1. One retry helper with a 30-minute budget for network-shaped failures (`gh`, `git fetch`,
   `git push`, `flutter pub get`).
2. GitHub writes split into **critical** (retried, then halt) and **display** (reconciled
   later, never fatal).
3. `ChainRun.run` turns every exception, not only `Halt`, into a halt report.

## Why

- `runGh` (`github.dart`) throws `GateError` on any non-zero exit. `ChainRun.run` catches only
  `Halt`. A dropped connection during `github.review`, `createIssue`, `markReady` or the
  preflight `editPr` ends the process with exit 2: no halt report, no `agent:halted` label, and
  `feature-run` stops.
- Only three call sites tolerate failure today (`updateBody`, `_syncChecklist`, the halt
  report), each with its own `try`.
- One chain shows 7 confirmed findings and no inline comments (PR #239): a failed write was
  swallowed and never retried.
- Any other exception (`FormatException` from a state file, `StateError` from `firstWhere`,
  `FileSystemException`) is an unreported crash.

## How it works

### Retry helper

New `lib/src/orchestrator/retry.dart`:

```dart
Future<T> retryInfra<T>(
  String what,
  Future<T> Function() run, {
  required bool Function(Object error) transient,
  required Future<void> Function(Duration) sleep,
  required DateTime Function() now,
  Duration budget = const Duration(minutes: 30),
  void Function(String line)? log,
});
```

- Delays: 5 s, 15 s, 45 s, then 2 min each, until `budget` is spent; then it rethrows as
  `InfraFailure(what, lastError)`.
- `transientText(String output)`: true for `Could not resolve host`, `Connection reset`,
  `Connection refused`, `timed out`, `TLS`, `EOF`, `HTTP 5\d\d`, `502`, `503`, `504`,
  `rate limit`, `secondary rate limit`, `abuse detection`, `Failed host lookup`,
  `Network is unreachable`. Keep the list in one constant.
- The budget comes from `Budgets.infraRetryMinutes` (`infra_retry_minutes: 30`).

Use it in:

- `runGh`: wrap the `shell.run`; a non-transient failure still throws `GateError` at once.
- `Repo.fetch`, and `Repo.push` (replacing its fixed three tries; a `rejected` push stays
  fatal).
- `ChainRun._pubGet` / `agentctl deps`.

`ChainRun` and `runGh` must take `sleep` and `now` injected, as `ChainRun` already does, so
tests never wait.

### Idempotent creates

A retried create must not duplicate:

- `createPr`: on retry, `findPr(head:)` first.
- `createIssue`: on retry, `findIssue(title)` first.
- `commentPr` / `commentIssue` / `review`: append a hidden marker
  `<!-- agentctl:<chain>:<key> -->` to the body; on retry, list existing comments and skip if
  the marker is present.

### Critical and display writes

| Kind | Calls | On failure after the retry budget |
| --- | --- | --- |
| Critical | preflight `findPr`/`createPr`, `github.review` (posting findings), `openSpecDefect`, `markReady` | `Halt(key, 'GitHub unreachable', infra: true)` |
| Display | PR body, labels, chain-issue checklist, board card, feature-PR chain list, cost comments | logged; a `needsSync` flag is set |

New `ChainRun.syncGitHub(status)`: recomputes the PR body, the label set
(`agent:running` / `agent:halted` / `agent:ready`), the checklist and the card from current
state and applies them, each in its own `try`. It replaces the scattered `updateBody`,
`_syncChecklist` and `setCard` calls. It runs at the end of every step, at halt, at wrap-up,
and at the start of the next run when `needsSync` was persisted (`<state>/needs-sync`).
Display writes get a short budget (two tries), not 30 minutes.

`postReview` verifies itself: after posting, it reads back the review comments and compares
the count of inline markers with `state.confirmed.length`; a mismatch is retried once, then
the missing findings are added to the review body.

### Every exit is a report

`Halt` gains `bool infra` (default false). `ChainRun.run`:

```
try { … } on Halt catch (h) { report; return 1; }
on InfraFailure catch (e) { report as Halt(infra: true); return 3; }
catch (e, st) { write st to <state>/crash-<ts>.log; report as
  Halt(currentKey, 'orchestrator error: <type>: <message>', infra: true); return 3; }
```

- `reportHalt` must not throw: every step inside it has its own `try`, and it always prints the
  report to stdout and appends the ledger record first.
- Exit code 3 means "infrastructure: safe to re-run unchanged". `just chain` and
  `just feature-run` re-run **once** after a 3, then stop.
- An `infra` halt does not write the halt memory of spec 08 (re-running it is the right thing).

### Agent launch failures

In `ChainRun.runAgent`, the transient branch resumes the session. When the failed run made no
API call (`o.calls == 0`), the session may not exist: retry with the same prompt and a **new**
session id instead of `--resume`.

## Tests

- New `retry_test.dart`: succeeds on the third try; gives up after the budget with
  `InfraFailure`; a non-transient error is rethrown at once; total injected sleep never
  exceeds the budget.
- `github_cli_test.dart`: `runGh` retries a `502`; a retried `createPr` whose first attempt
  actually succeeded returns the existing PR; a retried comment with its marker present posts
  nothing.
- `run_chain_test.dart`:
  - `_fake_github.dart` fails `editPr` three times: the run finishes, and the body is correct
    after the next `syncGitHub`;
  - it fails `review` for longer than the budget: exit 3, a `halt` ledger record with
    `infra: true`, `current.json` kept;
  - a gate fake that throws `StateError`: exit 3 and a crash log file exists;
  - an agent outcome `crash` with zero calls is retried with a different session id.
- `feature_run_test.dart`: an exit 3 from one chain is retried once.

## Acceptance

- `grep -n "on GateError" tool/agentctl/lib/src/orchestrator/run_chain.dart` shows no
  hand-written GitHub `try` outside `syncGitHub` and `reportHalt`.
- Pulling the network cable for two minutes mid-run (or `sudo ip link set … down`) delays the
  run and does not end it.

## Do

- Log each retry on one line: what, attempt, next delay.
- Record `{kind: 'retry', what, attempts, seconds}` in the ledger when a retry was needed.
- Update the interruption table in `workflow_resumability.md` with "network or GitHub down".

## Don't

- Don't retry a `GateError` that is not transient (`not logged in`, `not found`, a rejected
  push): they need a human.
- Don't retry agent **work** here. Gate failures and the ladder are not infrastructure.
- Don't let a display write block or halt a run.
- Don't sleep with `Future.delayed` directly; use the injected `sleep`.
