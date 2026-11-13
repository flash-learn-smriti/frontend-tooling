---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: tokens
priority: P0
depends_on: []
---
# 10. The red gate rejects tests that pass, or that fail for the wrong reason

Read `README.md` in this folder first, then "Test disputes" in
`docs/workflow/workflow_chain_run.md` and `tool/agentctl/prompts/test-writer.md`.

## What

1. `red` requires **every** planned case to fail, not at least one.
2. `red` classifies why each case fails and rejects harness errors.
3. The arbiter is given the disputed test's actual output.
4. Two disputes per step are allowed before a halt **(P)**.

## Why

- 22 of 49 implementer steps ended in a test dispute and the arbiter ruled **test wrong in 21**.
  Each costs a failed implementer run, an arbiter (187k tokens average) and a red-fix (138k):
  7.0M tokens directly, plus 7 halts from second disputes and pin disputes.
- The recorded causes are things a test run shows without any model: a missing mocktail
  fallback (three chains), a missing theme extension or localization delegate, a missing GetIt
  registration, a timer or animation still pending. 10 of 35 test-writer lessons are "vacuous
  or weak assertion": a case that passes without the change.
- The gate today passes when one case fails and the rest "already pass" (`redProblems` in
  `commands/red.dart`), and never looks at the error text.
- Arbiters reported they "could not run the test" (PRs #213, #217): they rule on a failure
  they cannot see.

## How it works

### Every case fails

In `red` (non-`fix`, non-`characterize`):

- A planned case that passes is a problem: `"N planned case(s) pass before any
  implementation"`, listed under the existing `already_passing` key.
- Exception: new optional step field `passes_at_red:` (a list of case names). Those may pass.
  `stepIssues` (`plan_check.dart`) checks every entry is one of the step's cases and that at
  least one case is not listed.

### Failing for the right reason

`TestOutcome.errors` already holds each failure's message. New pure function
`failureKind(String error)` in `flutter_tests.dart`:

| Kind | Rule (first match wins) |
| --- | --- |
| `stub` | contains `tdd-stub` |
| `harness` | matches any pattern in `harnessErrorPatterns` |
| `assertion` | contains `Expected:` or `Actual:` or `Which:` or `No matching calls` or `was not called` or `TestFailure` |
| `unknown` | anything else |

`harnessErrorPatterns` (one constant, each with a short hint):

- `registerFallbackValue` / `Bad state: A test tried to use .any.` : register the fallback in
  the package's `test/flutter_test_config.dart`
- `MissingStubError` / `No stub was found` / `type 'Null' is not a subtype` : stub the mocked
  call
- `is not registered inside GetIt` : register it in `setUp`
- `No Localizations found` / `No MaterialLocalizations` : add the localization delegates
- `No Material widget found` / `No Directionality widget` / `No MediaQuery` : wrap in the app
  harness
- `ThemeExtension` with `null` / `Null check operator used on a null value` : add the theme
  extensions the widget reads
- `ProviderNotFoundException` / `BlocProvider.of() called with a context` : provide the bloc
- `pumpAndSettle timed out` / `Test timed out` / `TimeoutException` : a pending timer or
  animation; pump a fixed duration
- `A Timer is still pending` / `LateInitializationError`

Verdict:

- any planned case of kind `harness`: problem `"N case(s) fail on test setup, not on the
  behaviour"`, new key `wrong_reason`: `[{case, kind, error: <first line>, hint}]`;
- `stub` and `assertion`: accepted;
- `unknown`: accepted, listed under new key `unclassified` (so the list can be tuned from
  real runs; spec 17 reports them).

`prompts/test-writer.md` "Check": replace "each case should fail because of a stub or a wrong
value" with the rule and the two new verdict keys.

### The arbiter sees the failure

In `ChainRun.arbitrate`: before launching, run the gate `t <dispute test_file>` through
`runGate` and add a brief section "What the disputed test does now" with its JSON verdict
(it is already capped by `agent_tools.dart`). When the dispute has no `test_file`, use the
step's test files. `prompts/arbiter.md`: say the output is in the brief and that the arbiter
cannot run tests.

### Two disputes per step **(P)**

`Budgets.disputesPerStep` (`disputes_per_step: 2`). `phaseGreen` halts on the dispute after
that many. Three halts came from a second, different flaw in the same step's tests; each
needed only another red-fix.

## Tests

- `flutter_tests_test.dart`: `failureKind` for one real message of each kind (take them from
  the halt comments and lessons; keep them as fixtures), including a message that contains
  both `tdd-stub` and a harness phrase (kind is `stub`).
- Red gate tests (extend the existing ones for `red`):
  - three cases, one passing: fails with `already_passing`; with that case in `passes_at_red`:
    passes;
  - a case failing with a `registerFallbackValue` error: fails with `wrong_reason` and the hint;
  - an unrecognised error: passes and appears in `unclassified`;
  - `--fix` and `characterize` behave exactly as before.
- `plan_format2_test.dart`: `passes_at_red` naming an unknown case, or naming every case, is a
  plan issue.
- `run_chain_test.dart`: the arbiter's brief contains the `t` verdict; a second dispute
  continues and a third halts with `disputes_per_step: 2`.

## Acceptance

- Running the new `red` against the red commits of general_settings 02-04, 03-02 and 03-04
  (check them out in a scratch worktree) reports a problem for each: these are the steps whose
  tests the arbiter later ruled wrong. Record what it reported in the PR description. If it
  reports nothing for one of them, say so; do not tune the patterns until it does.
- `just agentctl-test` clean.

## Do

- Keep `failureKind` pure and table-driven so a new pattern is one line and one fixture.
- Put the planner's side in `docs/guides/planning.md` and
  `.claude/skills/plan-feature/SKILL.md`: when a case legitimately passes at red (it pins
  behaviour that must not change), list it in `passes_at_red`.
- Update the red row of the table in `workflow_chain_run.md`.

## Don't

- Don't reject `unknown` failures. A false rejection burns a ladder; a false acceptance costs
  what it costs today.
- Don't parse stack traces or source code to classify; use the error message only.
- Don't change what `red --fix` requires.
- Don't let the arbiter run commands: its evidence comes from the orchestrator's gate run.
