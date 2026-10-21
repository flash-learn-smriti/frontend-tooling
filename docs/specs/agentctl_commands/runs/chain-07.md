---
tags: [chain-run]
topic: agentctl_commands
chain: "07"
finished: 2026-10-21
cost_usd: 2.73
tokens_m: 3.53
tokens: 3529637
tokens_input: 214
tokens_output: 54156
tokens_cache_read: 3002735
tokens_cache_write: 472532
agent_runs: 17
opus_cost_usd: 0.00
review_cost_usd: 1.12
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 25.1
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 8.2
deferred_findings: 0
overrides: 0
---
# Chain 07 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 07-01 | red | test-writer | 2 | 1 | 16 | 48.1k | 660.0k | 0.0k / 8.7k / 651.2k | $0.32 |
| 07-01 | green | implementer | 1 | 1 | 5 | 36.3k | 174.0k | 0.0k / 3.4k / 170.6k | $0.16 |
| 07-02 | green | implementer | 1 | 1 | 6 | 41.4k | 227.5k | 0.0k / 3.0k / 224.5k | $0.18 |
| 07-03 | green | implementer | 1 | 1 | 7 | 37.8k | 233.2k | 0.0k / 3.7k / 229.6k | $0.18 |
| 07-04 | green | implementer | 1 | 1 | 9 | 43.7k | 348.7k | 0.0k / 5.6k / 343.1k | $0.23 |
| 07-05 | green | implementer | 1 | 1 | 7 | 38.5k | 245.1k | 0.0k / 4.0k / 241.1k | $0.19 |
| 07-06 | green | implementer | 1 | 1 | 7 | 36.7k | 232.7k | 0.0k / 2.9k / 229.8k | $0.17 |
| 07-07 | green | implementer | 1 | 1 | 7 | 39.0k | 249.1k | 0.0k / 3.8k / 245.3k | $0.18 |
| review | spec/07-01 | spec-reviewer | — | 1 | 3 | 26.8k | 72.8k | 0.0k / 1.4k / 71.4k | $0.10 |
| review | spec/07-02 | spec-reviewer | — | 1 | 4 | 25.8k | 90.9k | 0.0k / 1.3k / 89.5k | $0.10 |
| review | spec/07-03 | spec-reviewer | — | 1 | 5 | 24.4k | 105.5k | 0.0k / 1.5k / 103.9k | $0.09 |
| review | spec/07-04 | spec-reviewer | — | 1 | 7 | 30.1k | 175.2k | 0.0k / 3.0k / 172.2k | $0.14 |
| review | spec/07-05 | spec-reviewer | — | 1 | 5 | 28.2k | 124.4k | 0.0k / 2.1k / 122.3k | $0.12 |
| review | spec/07-06 | spec-reviewer | — | 1 | 5 | 27.8k | 111.5k | 0.0k / 1.9k / 109.6k | $0.11 |
| review | spec/07-07 | spec-reviewer | — | 1 | 4 | 24.3k | 84.6k | 0.0k / 1.3k / 83.2k | $0.09 |
| review | quality/B1 | quality-reviewer | — | 1 | 8 | 52.5k | 335.0k | 0.0k / 5.9k / 329.1k | $0.27 |
| review | quality/B1-skeptic | skeptic | — | 1 | 2 | 29.8k | 59.4k | 0.0k / 0.6k / 58.8k | $0.10 |

**Per role:** test-writer 660.0k ($0.32) · implementer 1.71M ($1.29) · spec-reviewer 764.9k ($0.75) · quality-reviewer 335.0k ($0.27) · skeptic 59.4k ($0.10)

**Chain total:** 3.53M tokens · $2.73 (notional on the Max plan) · 17 agent runs ·
active 0h 25m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 07-01/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 660005 | 48.1k | 4.3 |
| 07-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 173994 | 36.3k | 0.5 |
| 07-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 227526 | 41.4k | 0.6 |
| 07-03/green | implementer | sonnet low | 1 | 1 | success | 11 | 233242 | 37.8k | 0.8 |
| 07-04/green | implementer | sonnet low | 1 | 1 | success | 13 | 348677 | 43.7k | 0.9 |
| 07-05/green | implementer | sonnet low | 1 | 1 | success | 10 | 245135 | 38.5k | 1.1 |
| 07-06/green | implementer | sonnet low | 1 | 1 | success | 10 | 232731 | 36.7k | 0.5 |
| 07-07/green | implementer | sonnet low | 1 | 1 | success | 11 | 249076 | 39.0k | 0.5 |
| review/spec/07-01 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 72844 | 26.8k | 0.2 |
| review/spec/07-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 90878 | 25.8k | 0.7 |
| review/spec/07-03 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 105452 | 24.4k | 0.2 |
| review/spec/07-04 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 175194 | 30.1k | 0.8 |
| review/spec/07-05 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 124432 | 28.2k | 0.4 |
| review/spec/07-06 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 111488 | 27.8k | 0.2 |
| review/spec/07-07 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 84583 | 24.3k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 16 | 335013 | 52.5k | 0.9 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 59367 | 29.8k | 0.4 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 1 | 0 | 0.0 | 0.0 |  |  |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.5 | 0.1 |  |  |
| check | 7 | 0 | 0.9 | 0.9 |  |  |
| chain-gate | 1 | 0 | 6.3 | 6.3 | 25 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 1 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
