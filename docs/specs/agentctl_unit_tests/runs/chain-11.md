---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "11"
finished: 2026-10-25
cost_usd: 1.89
tokens_m: 3.95
tokens: 3952275
tokens_input: 194
tokens_output: 58029
tokens_cache_read: 3442224
tokens_cache_write: 451828
agent_runs: 13
opus_cost_usd: 0.00
review_cost_usd: 0.61
gate_failures: 2
halts: 1
max_rung: 2
runs: 2
active_minutes: 23.3
halted_minutes: 795.2
slept_minutes: 0.0
gate_minutes: 10.6
deferred_findings: 0
overrides: 0
---
# Chain 11 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 11-01 | red | test-writer | 2 | 2 | 31 | 70.2k | 1.55M | 0.1k / 0.3k / 1.55M | $0.00 |
| 11-02 | red | test-writer | 2 | 1 | 9 | 43.2k | 333.6k | 0.0k / 6.4k / 327.2k | $0.27 |
| 11-03 | red | test-writer | 2 | 1 | 13 | 57.2k | 573.7k | 0.0k / 8.9k / 564.8k | $0.34 |
| 11-04 | red | test-writer | 2 | 1 | 7 | 45.5k | 272.6k | 0.0k / 5.8k / 266.7k | $0.23 |
| 11-05 | red | test-writer | 2 | 1 | 10 | 41.7k | 349.6k | 0.0k / 4.9k / 344.7k | $0.21 |
| 11-06 | red | test-writer | 2 | 1 | 8 | 45.3k | 300.5k | 0.0k / 4.7k / 295.8k | $0.22 |
| review | quality/B1 | quality-reviewer | — | 1 | 5 | 35.3k | 170.0k | 0.0k / 5.3k / 164.7k | $0.21 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 31.7k | 93.0k | 0.0k / 1.4k / 91.6k | $0.15 |
| review | quality/Q1-fix | fixer | 1 | 1 | 6 | 35.1k | 188.8k | 0.0k / 2.8k / 186.1k | $0.16 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 26.8k | 77.2k | 0.0k / 0.8k / 76.4k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.1k | 9.7k | 0.0k / 0.6k / 9.1k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 21.6k | 37.7k | 0.0k / 16.1k / 21.6k | $0.01 |

**Per role:** test-writer 3.38M ($1.26) · quality-reviewer 170.0k ($0.21) · skeptic 93.0k ($0.15) · fixer 266.0k ($0.25) · lesson-scribe 9.7k ($0.00) · scribe 37.7k ($0.01)

**Chain total:** 3.95M tokens · $1.89 (notional on the Max plan) · 13 agent runs ·
active 0h 23m · halted 13h 15m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 11-01/red | test-writer | sonnet medium | 2 | 1 | budget_exceeded | 19 | 1023674 | 70.2k | 0.0 |
| 11-01/red | test-writer | sonnet medium | 2 | 2 | budget_exceeded | 12 | 522273 | 52.3k | 0.0 |
| 11-02/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 333630 | 43.2k | 0.7 |
| 11-03/red | test-writer | sonnet medium | 2 | 1 | success | 16 | 573656 | 57.2k | 1.1 |
| 11-04/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 272567 | 45.5k | 0.7 |
| 11-05/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 349568 | 41.7k | 0.6 |
| 11-06/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 300480 | 45.3k | 0.6 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 12 | 170045 | 35.3k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 92981 | 31.7k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 10 | 188832 | 35.1k | 0.5 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 77174 | 26.8k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9690 | 9.1k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 37705 | 21.6k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 8 | 2 | 0.0 | 0.0 |  |  |
| polish | 6 | 0 | 0.6 | 0.1 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.9 | 6.7 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 2 | 0 | 0.1 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 3 | 1 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 11-01 | red | 2 | tool/agentctl: tests do not compile | characterize: 3 planned case(s) fail: tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart: "a plan with a plan-check issue throws 'plan-check failed:' listing the issue indented, before any git call (A17)", tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart: "on feat-topic--01 with a clean tree, chain 02's preflight goes on and switches to feat-topic--02 (A17)", tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart: "uncommitted changes with this chain's current.json go on and log the next unit as resuming its role and session (A17)" |
| halt | 11-01/red |  | 1 | characterize: 3 planned case(s) fail: tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart: "a plan with a plan-check issue throws 'plan-check failed:' listing the issue indented, before any git call (A17)", tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart: "on feat-topic--01 with a clean tree, chain 02's preflight goes on and switches to feat-topic--02 (A17)", tool/agentctl/test/chain/presentation/run/preflight_guards_test.dart: "uncommitted changes with this chain's current.json go on and log the next unit as resuming its role and session (A17)" |  |
