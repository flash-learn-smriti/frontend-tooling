---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "07"
finished: 2026-10-24
cost_usd: 1.71
tokens_m: 2.05
tokens: 2054472
tokens_input: 116
tokens_output: 48393
tokens_cache_read: 1737761
tokens_cache_write: 268202
agent_runs: 9
opus_cost_usd: 0.00
review_cost_usd: 0.47
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 18.8
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 10.4
deferred_findings: 0
overrides: 0
---
# Chain 07 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 07-01 | red | test-writer | 2 | 1 | 11 | 49.8k | 429.6k | 0.0k / 8.8k / 420.9k | $0.29 |
| 07-02 | red | test-writer | 2 | 1 | 8 | 37.7k | 265.2k | 0.0k / 6.8k / 258.4k | $0.21 |
| 07-03 | red | test-writer | 2 | 1 | 9 | 44.0k | 329.6k | 0.0k / 9.6k / 320.0k | $0.27 |
| 07-04 | red | test-writer | 2 | 1 | 8 | 41.0k | 260.5k | 0.0k / 7.5k / 253.0k | $0.23 |
| 07-05 | red | test-writer | 2 | 1 | 10 | 46.9k | 388.5k | 0.0k / 5.9k / 382.6k | $0.25 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 32.6k | 96.7k | 0.0k / 2.0k / 94.7k | $0.13 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 32.8k | 93.1k | 0.0k / 1.3k / 91.8k | $0.13 |
| review | quality/Q1-fix | fixer | 1 | 1 | 5 | 41.1k | 181.9k | 0.0k / 6.1k / 175.8k | $0.21 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.7k | 9.2k | 0.0k / 0.5k / 8.7k | $0.00 |

**Per role:** test-writer 1.67M ($1.24) · quality-reviewer 96.7k ($0.13) · skeptic 93.1k ($0.13) · fixer 181.9k ($0.21) · lesson-scribe 9.2k ($0.00)

**Chain total:** 2.05M tokens · $1.71 (notional on the Max plan) · 9 agent runs ·
active 0h 18m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 07-01/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 429645 | 49.8k | 1.0 |
| 07-02/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 265243 | 37.7k | 0.8 |
| 07-03/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 329603 | 44.0k | 1.0 |
| 07-04/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 260529 | 41.0k | 0.8 |
| 07-05/red | test-writer | sonnet medium | 2 | 1 | success | 18 | 388542 | 46.9k | 0.7 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 96711 | 32.6k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 93093 | 32.8k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 13 | 181937 | 41.1k | 0.7 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9169 | 8.7k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| polish | 5 | 0 | 0.4 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.9 | 6.6 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 0 | 1 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
