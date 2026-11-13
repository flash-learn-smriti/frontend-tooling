---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "12"
finished: 2026-10-25
cost_usd: 1.30
tokens_m: 1.57
tokens: 1568784
tokens_input: 100
tokens_output: 35764
tokens_cache_read: 1322716
tokens_cache_write: 210204
agent_runs: 8
opus_cost_usd: 0.00
review_cost_usd: 0.42
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 17.6
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 10.6
deferred_findings: 0
overrides: 0
---
# Chain 12 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 12-01 | red | test-writer | 2 | 1 | 8 | 40.4k | 256.9k | 0.0k / 7.3k / 249.6k | $0.22 |
| 12-02 | red | test-writer | 2 | 1 | 8 | 39.8k | 260.7k | 0.0k / 5.6k / 255.1k | $0.20 |
| 12-03 | red | test-writer | 2 | 1 | 10 | 41.4k | 331.6k | 0.0k / 7.4k / 324.1k | $0.24 |
| 12-04 | red | test-writer | 2 | 1 | 8 | 38.5k | 259.1k | 0.0k / 7.6k / 251.5k | $0.22 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 39.3k | 201.3k | 0.0k / 3.5k / 197.8k | $0.18 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 30.1k | 115.6k | 0.0k / 1.5k / 114.1k | $0.12 |
| review | quality/Q2-fix | fixer | 1 | 1 | 5 | 30.0k | 133.9k | 0.0k / 1.8k / 132.1k | $0.12 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.7k | 9.7k | 0.0k / 1.0k / 8.7k | $0.00 |

**Per role:** test-writer 1.11M ($0.88) · quality-reviewer 201.3k ($0.18) · skeptic 115.6k ($0.12) · fixer 133.9k ($0.12) · lesson-scribe 9.7k ($0.00)

**Chain total:** 1.57M tokens · $1.30 (notional on the Max plan) · 8 agent runs ·
active 0h 17m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 12-01/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 256947 | 40.4k | 0.8 |
| 12-02/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 260692 | 39.8k | 0.6 |
| 12-03/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 331567 | 41.4k | 0.9 |
| 12-04/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 259144 | 38.5k | 0.8 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 201297 | 39.3k | 0.5 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 115604 | 30.1k | 0.2 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 7 | 133863 | 30.0k | 0.4 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9670 | 8.7k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 4 | 0 | 0.1 | 0.0 |  |  |
| polish | 4 | 0 | 0.4 | 0.1 |  |  |
| check | 4 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 10.0 | 6.7 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 2 | 1 | 1 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
