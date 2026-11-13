---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: brittleness
priority: P0
depends_on: []
---
# 14. Review fixes: one fixer, a short ladder, and deferral instead of a halt

Read `README.md` in this folder first, then "Chain gate, review and wrap-up" in
`docs/workflow/workflow_chain_run.md`.

## What

1. Every confirmed finding is fixed by one `fixer` run. The pin (test-writer) then fix
   (implementer) pair is removed **(P)**.
2. A finding may name tests to delete or rename, and the gate allows exactly those.
3. Remediation stops at rung 2. A finding still unfixed is **deferred**: its partial work is
   discarded, it stays on the PR as an open comment, and the chain carries on to wrap-up.

## Why

- 12 of 34 halts happened in the review stage, and 9 of 42 confirmed findings ended up fixed
  by hand anyway.
- The pin flow fights the chain's own tests: three halts where the pin contradicted a frozen
  test of the same chain ("the implementer disputed a review pin"), two where a finding about
  a test file could not be pinned at all ("no test fails"), one where the pin test was itself
  flagged for deletion by the next review stage. One finding cost 1.98M tokens across five
  test-writer rungs and a diagnosis.
- Four halts were findings that say "delete this test" or "rename this test", which the
  `quick` and `pkg-green` gates reject as test drift ("tests removed or weakened"). Two fixers
  in a row hit the same wall each time, in three consecutive chains.
- Most findings are convention or test-quality. A human reviews the PR in any case, so an
  unfixed finding costs a review comment, while a halt costs a stopped feature run: single
  halts lasted up to 431 minutes.

## How it works

### Finding schema

Add to `_finding` in `roles.dart` an optional array `remove_tests`: test names (as declared)
or test file paths that the fix must delete or rename. Reviewer prompts
(`spec-reviewer.md`, `quality-reviewer.md`): "Fill `remove_tests` only when the fix is to
delete or rename those tests; otherwise leave it empty." The skeptic's brief shows the field,
so a wrong one is refuted with the finding.

### One fixer per finding

`fixFinding` becomes, for every confirmed finding:

- role `fixer`, key `review/<stage>/<id>-fix`, ladder capped at rung
  `Budgets.reviewMaxRung` (`review_max_rung: 2`) through the `maxRung` of spec 12 if present,
  otherwise by passing a rung limit to `climb`;
- gate: `quick <topic> --since=<head>` plus, when relevant:
  - `--require-new-test=<package dir>` for a `correctness` or `spec` finding whose file is
    under `lib/`: `quick` fails with `"no test was added for the fix"` unless the package's
    test snapshot has at least one new test declaration since `<head>`;
  - `--allow-removed=<path to a JSON file in the state dir>` holding the finding's
    `remove_tests`: `snapshotRegressions` ignores a removed or renamed declaration, a deleted
    file, or an assertion-count drop in a file, when it matches an allowed entry;
- brief: as today's fixer brief, plus for correctness findings: "Add or strengthen a test that
  fails without your fix and passes with it", and for `remove_tests`: "The gate allows
  removing exactly these tests: …".

Delete the pin path: the `review-pin` commit, the `pin` and `pkg-green` gates
(`orchestrator_gates.dart`, their `case` branches in `agentctl.dart`), the "pin" paragraph of
`prompts/test-writer.md` and the `pin` mention in `pre_edit.sh`. Keep `review-pin` in `phases`
(`trailers.dart`) so old history parses.

### Deferral

When `climb` for a finding ends in any `Halt` (ladder exhausted at the cap, stuck, two
disputes, step too big), `runReview` catches it **for review fixes only** and:

1. Discards the attempt's work: `git restore --staged --worktree -- packages apps pubspec.lock`
   and `git clean -fd -- packages apps`. The tree is back at the last commit.
2. Commits an empty commit `chore(<topic>): defer review finding <id>` with trailers
   `Agent-Phase: review-defer`, `Agent-Review`, `Agent-Finding`. Add `review-defer` to
   `phases`. Git is the record, so a re-run on another machine does not retry it.
3. Marks the finding `deferred` with the halt's reason in `ReviewState`.
4. Replies on the finding's inline PR comment (or adds a PR comment when there is none):
   "**Not fixed by the agent** — <reason>. Left for the reviewer."
5. Carries on with the next finding.

`runReview` skips a finding that has a `review-fix`, `review-defer` or `human` commit.

The chain gate after the review runs only if at least one fix was committed.

Wrap-up: the PR body gets a "Deferred findings" table (id, title, file, reason); the PR is
still marked ready and labelled `agent:ready`, plus `agent:deferred` when the table is not
empty. Halts that are **not** deferrable keep halting: a protected-path change, a secret hit,
a golden changed outside snap, an infrastructure failure, the chain token budget.

## Tests

- `orchestrator_gates` tests for `quick`:
  - `--require-new-test`: fails with no new declaration, passes with one;
  - `--allow-removed`: deleting an allowed test file passes; deleting another still fails;
    renaming an allowed test passes; an assertion drop in an unrelated file still fails.
- `run_chain_test.dart`:
  - a correctness finding: one `fixer` launch, no `test-writer` or `implementer` launch, gate
    args contain `--require-new-test`;
  - a finding with `remove_tests`: the gate args contain `--allow-removed` and the JSON file
    holds the names;
  - a finding whose gate always fails: launches stop at rung 2, the worktree is clean, a
    `review-defer` commit exists, the fake GitHub has the "Not fixed by the agent" reply, the
    **next** finding is processed, and the run reaches wrap-up with exit 0;
  - re-running after that: the deferred finding is not attempted again;
  - a human commit on `review/<stage>/<id>` still resolves the finding;
  - a secret or protected-path halt during a review fix still halts the run.
- `pr_body` test: the deferred table renders, and the label set includes `agent:deferred`.

## Acceptance

- Replaying the four "tests removed or weakened" halts and the four "disputed a review pin"
  halts as fixtures: none halts; each ends fixed or deferred.
- `grep -rn "review-pin\|pkg-green\|pkgGreen" tool/agentctl/lib` shows only the `phases` set.

## Do

- Discard only inside `packages`, `apps` and `pubspec.lock`. Never touch `docs/`, `tool/` or
  the state dir when cleaning.
- Record `{kind: 'deferred', id, reason}` in the ledger.
- Ensure the label `agent:deferred` exists (`ensureLabel`) where the other labels are created.
- Update the review flow diagram and step 5 in `workflow_chain_run.md`, the roles table, the
  phases list in `workflow_resumability.md`, and W16.

## Don't

- Don't defer silently: every deferred finding must be visible on the PR and in the body.
- Don't let `--allow-removed` come from anything but a skeptic-confirmed finding's
  `remove_tests`.
- Don't batch several findings into one fixer run: a failure could not be attributed, and one
  bad finding would discard the others' fixes.
- Don't defer step-phase failures (red, green, polish, check) or the chain gate. Only review
  fixes.
- Don't `git clean` with `-x`: ignored build output and the env files must survive.
