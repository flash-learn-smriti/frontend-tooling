---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "09"
finished: 2026-10-24
cost_usd: 1.85
tokens_m: 2.57
tokens: 2573082
tokens_input: 138
tokens_output: 48076
tokens_cache_read: 2238742
tokens_cache_write: 286126
agent_runs: 8
opus_cost_usd: 0.00
review_cost_usd: 0.16
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 16.8
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 7.5
deferred_findings: 0
overrides: 0
---
# Chain 09 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 09-01 | red | test-writer | 2 | 1 | 5 | 32.3k | 147.0k | 0.0k / 2.9k / 144.1k | $0.14 |
| 09-02 | red | test-writer | 2 | 1 | 9 | 37.2k | 274.1k | 0.0k / 5.1k / 269.0k | $0.19 |
| 09-03 | red | test-writer | 2 | 1 | 10 | 43.0k | 358.1k | 0.0k / 6.4k / 351.7k | $0.23 |
| 09-04 | red | test-writer | 2 | 1 | 10 | 41.7k | 350.1k | 0.0k / 8.3k / 341.8k | $0.25 |
| 09-05 | red | test-writer | 2 | 1 | 9 | 52.7k | 385.9k | 0.0k / 7.4k / 378.5k | $0.28 |
| 09-06 | red | test-writer | 2 | 1 | 11 | 44.0k | 395.3k | 0.0k / 7.0k / 388.3k | $0.25 |
| 09-07 | red | test-writer | 2 | 1 | 12 | 62.2k | 555.7k | 0.0k / 8.7k / 546.9k | $0.35 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 38.9k | 106.8k | 0.0k / 2.3k / 104.5k | $0.16 |

**Per role:** test-writer 2.47M ($1.69) · quality-reviewer 106.8k ($0.16)

**Chain total:** 2.57M tokens · $1.85 (notional on the Max plan) · 8 agent runs ·
active 0h 16m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 09-01/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 147029 | 32.3k | 0.4 |
| 09-02/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 274149 | 37.2k | 0.6 |
| 09-03/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 358125 | 43.0k | 0.7 |
| 09-04/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 350054 | 41.7k | 0.9 |
| 09-05/red | test-writer | sonnet medium | 2 | 1 | success | 21 | 385950 | 52.7k | 0.8 |
| 09-06/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 395281 | 44.0k | 0.8 |
| 09-07/red | test-writer | sonnet medium | 2 | 1 | success | 24 | 555675 | 62.2k | 1.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 106819 | 38.9k | 0.3 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 7 | 0 | 0.0 | 0.0 |  |  |
| polish | 7 | 0 | 0.7 | 0.1 |  |  |
| check | 7 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 6.8 | 6.8 | 25 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 0 | 0 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
