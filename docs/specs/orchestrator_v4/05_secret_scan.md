---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: security
priority: P1
depends_on: []
---
# 05. Nothing the orchestrator publishes may contain a dev secret

Read `README.md` in this folder first, then W51 in `docs/workflow/workflow_decisions.md`.

## What

Before the orchestrator commits, pushes, or sends any text to GitHub, it scans that content for
the secret values present in the worktree and halts if one appears.

## Why

- Since W51 a worktree holds the developer's real `packages/core/env/.env.dev` and
  `apps/smriti/tls/`. The compiler needs the env bake, so the sandbox cannot deny reading it,
  and `cat` works where the `Read` deny rule does not.
- With the network closed (spec 03) one channel remains: the orchestrator itself. It commits
  and pushes agent-written files, and posts agent-written text (review findings, summaries,
  dispute claims, lessons, the PR narrative) to GitHub. An agent only has to write a secret
  into a test fixture or a finding body.
- `neverStaged` keeps the env *files* out of commits. Nothing checks for their *values*.

## How it works

New `lib/src/orchestrator/secrets.dart`:

- `SecretSet.load(ws)` collects values, never logging them:
  - from `packages/core/env/.env.dev` (`envDir` in `feature.dart`): the value of every key
    whose name matches `KEY|SECRET|TOKEN|PASSWORD|PASS|DSN|PRIVATE|CREDENTIAL` (case
    insensitive), when the value is at least 12 characters and is not the value the same key
    has in `.env.example`;
  - from every file under `apps/smriti/tls/` whose content contains `PRIVATE KEY`: each
    base64 body line of at least 40 characters;
  - from the orchestrator's environment: the value of every `ANTHROPIC_*` and `CLAUDE_*`
    variable whose name matches the same pattern (they are passed through to agents by
    `_passThrough` in `entry.dart`).
- `SecretSet.find(text)` returns the **names** (key or file name) whose value occurs in `text`.
- `SecretSet.redact(text)` replaces each value with `[redacted:<name>]`.

Where it is applied:

| Place | Action on a hit |
| --- | --- |
| `Repo.commit`, on the added lines of the changes about to be staged (`git diff` plus the content of untracked files in scope) | `Halt(step, 'a secret value appears in the changes', details: names and file paths)`; nothing is staged |
| Every `GitHub` write that carries text (`createPr`, `editPr` body, `commentPr`, `commentIssue`, `review`, `createIssue`, `editIssue`) | `redact`, then send, and append a ledger record `{kind: 'redacted', where, names}` |
| The transcript and brief files in the state dir | no action (machine-local) |

Wrap the GitHub writes once, in a `RedactingGitHub implements GitHub` decorator constructed in
`runChainCommand`, rather than at each call site.

A commit hit halts rather than redacts because the agent put the value in source on purpose or
by a serious mistake; a human should look.

## Tests

- New `secrets_test.dart`:
  - a key named `POSTHOG_API_KEY` with a 20-character value is collected; `API_URL` is not; a
    key whose value equals `.env.example`'s is not; an 8-character value is not;
  - `find` returns names only; `redact` leaves no value in the output;
  - a missing `.env.dev` or `tls/` yields an empty set.
- `run_chain_test.dart`:
  - a fake agent writes the secret value into a test file: the phase commit halts, and the
    fake repo has no new commit;
  - a fake reviewer returns a finding whose body contains the value: the text recorded by
    `_fake_github.dart` contains `[redacted:` and not the value, and the ledger has a
    `redacted` record.

## Acceptance

- `grep -rn "SecretSet" tool/agentctl/lib` shows it used in `Repo.commit` and in the GitHub
  decorator only.
- The halt report for a hit names the file and the key, and never prints the value (assert it
  in the test).

## Do

- Load the set once per run; reload it if `.env.dev`'s modification time changes.
- Keep the name pattern and the minimum length as constants with a comment saying why.
- Add rule text to row 2 of the table in `workflow_enforcement.md`.

## Don't

- Don't print, log, or put a secret value in an exception message, a ledger record or a test
  failure message. Use fixed fake values in tests.
- Don't scan for every env value: URLs and feature flags would halt ordinary work.
- Don't try to detect encoded or split secrets. This closes the plain channel; say so in the
  doc.
- Don't change `neverStaged`.
