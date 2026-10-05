---
tags:
  - spec
  - orchestrator-v4
topic: orchestrator_v4
area: tokens
priority: P1
depends_on: []
---
# 12. A configurable ladder that stops when it is not getting anywhere

Read `README.md` in this folder first, then `docs/workflow/workflow_roles_and_models.md`.

## What

1. The ladder and each role's start and top rung come from `config.yaml`.
2. The test-writer starts at rung 2 (Sonnet medium).
3. A phase whose gate fails the **same way** repeatedly skips ahead, then halts as *stuck*
   instead of climbing every rung.

## Why

- The ladder is a constant (`ladder` in `roles.dart`) and every role starts at rung 1. The
  owner decided the test-writer should start higher: its rung-1 output passes the gate (51 of
  57 steps) but is ruled wrong later in 45 % of implementer steps.
- Rungs do not help when the gate cannot pass:
  - orchestrator_v3 05-03 `check`: 19 gate failures, five fixer rungs and an Opus diagnosis,
    2.99M tokens, on a scanner limitation;
  - 05-02 `check`: five rungs and a diagnosis, 0.76M, on a scanner bug;
  - the S1 pin of the same chain: 11 identical failures ("no test fails"), five rungs and a
    diagnosis, 1.98M.
  Together 61 % of that chain's cost. Agents wrote "same result as the previous attempt" in
  their notes; nothing read it.
- Where a higher rung did help, it was one step up: green passed at rung 1 in 42 of 49 steps,
  rung 2 in 5, rung 3 in 2. No phase that an agent could finish needed rung 4 or 5.

## How it works

### Config

`tool/agentctl/config.yaml`:

```yaml
ladder:
  - {model: sonnet, effort: low}
  - {model: sonnet, effort: medium}
  - {model: sonnet, effort: high}
  - {model: opus, effort: medium}
  - {model: opus, effort: high}
roles:
  test-writer: {start_rung: 2}
  # any ladder role: start_rung, max_rung
```

- New `LadderConfig` in `config.dart`, loaded next to `Budgets`: the rung list (at least one;
  `model` one of `haiku`, `sonnet`, `opus`; `effort` one of `low`, `medium`, `high`) and a map
  role → `{startRung, maxRung}`. Unknown role names, or `start_rung > max_rung`, or a rung
  beyond the list, are `GateError`s. With no `ladder:` key the defaults equal today's
  constant, so behaviour is unchanged until the file says otherwise.
- `ChainRun` takes the `LadderConfig`. `climb` uses the role's start rung as the default for
  `startRung` and stops after the role's max rung.
- Remove every literal `5`: the brief headers ("Rung $rung of 5"), the halt reason
  ("after all 5 rungs"), the diagnosis condition (`rung.number == 5` becomes "the last rung
  this role may use, when it is not the first").
- Commit `test-writer: {start_rung: 2}` in `config.yaml` with this change.

### Failure fingerprint

`GateOutcome.fingerprint` (`gate_runner.dart`): a hash of the verdict JSON with volatile keys
removed (`report`, `gate`, and the keys the orchestrator adds: `agent_dispute`,
`agent_blocked`, `agent_budget`), keys sorted. Two failures with the same fingerprint failed
the same way.

### No-progress rules in `climb`

After each failed attempt, compare its fingerprint with the earlier failures of this phase
(including `prior`):

| Situation | Action |
| --- | --- |
| Same as the previous attempt's | skip the remaining attempts of this rung **and** every later rung with the same model; continue at the first rung with a different model |
| The same fingerprint has now occurred 3 times in this phase | `Halt(key, 'stuck: the gate failed the same way 3 times', …)` with the gate result and the last agent's notes |
| Same as the previous attempt's and no later rung has a different model | the same *stuck* halt |
| Different from the previous attempt's | carry on as today |

`Budgets.stuckAfter` (`stuck_after: 3`).

The diagnostician runs only when the ladder reaches its last rung without being stuck. A
*stuck* halt never launches it.

Ledger: `{kind: 'no_progress', key, rung, fingerprint, action: 'skip' | 'halt'}`.

### What the next attempt is told

`failuresSection` (`briefs.dart`): when the last two failures share a fingerprint, add one
line before the latest failure: "The previous attempt changed nothing the gate can see: the
result below is identical to the one before it. If the gate cannot pass without changing a
frozen test or `tool/`, return `test_dispute` with the evidence."

## Tests

- `config_test.dart`: ladder and roles load; defaults equal the old constant; each invalid
  shape is rejected with a message naming the key.
- `orchestrator_units_test.dart`: `fingerprint` ignores `report` and `agent_*` keys and key
  order; differs when `failing_tests` differs.
- `run_chain_test.dart` (fake gate returning scripted verdicts):
  - test-writer's first launch is at rung 2 with `start_rung: 2`;
  - identical failure twice at Sonnet low: the next launch is Opus (rungs 2 and 3 skipped);
  - identical failure three times: halt with reason starting `stuck:`, no diagnostician
    launch, and the fake runner's launch count is 3;
  - failures that differ each time climb every rung as before and the diagnostician runs
    before the last rung;
  - a role with `max_rung: 2` halts after rung 2.

## Acceptance

- Replaying the 05-03 scenario (a gate that always returns "4 planned case(s) missing") costs
  three launches, not eleven.
- `grep -n "of 5\|== 5\|all 5" tool/agentctl/lib` returns nothing.

## Do

- Keep `attempts_per_rung` and the per-run and per-phase token budgets exactly as they are;
  this adds an earlier exit, it does not replace them.
- Show the rung as `rung N` in logs, briefs and the PR cost table without a total.
- Update the ladder diagram and table in `workflow_roles_and_models.md`, and W13.

## Don't

- Don't shorten the default ladder in this change. Whether rungs 4 and 5 stay is a decision
  for the owner once spec 17's data exists.
- Don't treat two **different** failures as progress worth a halt or a skip: only identical
  fingerprints count.
- Don't hash the raw gate output; timestamps and durations make every run unique.
- Don't apply `start_rung` to fixed-model roles (reviewers, skeptic, arbiter, scribes).
