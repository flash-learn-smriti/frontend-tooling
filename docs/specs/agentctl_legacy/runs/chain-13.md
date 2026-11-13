---
tags: [chain-run]
topic: agentctl_legacy
chain: "13"
finished: 2026-11-06
cost_usd: 3.16
tokens_m: 4.25
tokens: 4248639
tokens_input: 266
tokens_output: 57628
tokens_cache_read: 3629049
tokens_cache_write: 561696
agent_runs: 21
opus_cost_usd: 0.00
review_cost_usd: 1.62
gate_failures: 0
halts: 0
max_rung: 1
runs: 1
active_minutes: 27.6
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 11.1
deferred_findings: 0
overrides: 0
---
# Chain 13 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 13-01 | green | implementer | 1 | 1 | 8 | 39.6k | 268.4k | 0.0k / 5.1k / 263.2k | $0.23 |
| 13-02 | green | implementer | 1 | 1 | 14 | 45.3k | 521.0k | 0.0k / 7.0k / 513.9k | $0.27 |
| 13-03 | green | implementer | 1 | 1 | 14 | 47.2k | 520.9k | 0.0k / 8.5k / 512.4k | $0.29 |
| 13-04 | green | implementer | 1 | 1 | 9 | 43.0k | 323.8k | 0.0k / 5.3k / 318.4k | $0.22 |
| 13-05 | green | implementer | 1 | 1 | 13 | 41.2k | 469.4k | 0.0k / 4.3k / 465.0k | $0.22 |
| 13-06 | green | implementer | 1 | 1 | 11 | 37.8k | 378.5k | 0.0k / 3.3k / 375.2k | $0.19 |
| 13-07 | green | implementer | 1 | 1 | 6 | 30.9k | 177.1k | 0.0k / 1.5k / 175.5k | $0.12 |
| review | spec/13-01 | spec-reviewer | — | 1 | 2 | 21.5k | 43.2k | 0.0k / 0.9k / 42.3k | $0.10 |
| review | spec/13-02 | spec-reviewer | — | 1 | 3 | 29.9k | 88.4k | 0.0k / 1.1k / 87.3k | $0.11 |
| review | spec/13-03 | spec-reviewer | — | 1 | 3 | 24.5k | 71.8k | 0.0k / 1.3k / 70.5k | $0.09 |
| review | spec/13-04 | spec-reviewer | — | 1 | 4 | 23.4k | 91.4k | 0.0k / 1.2k / 90.1k | $0.09 |
| review | spec/13-05 | spec-reviewer | — | 1 | 4 | 45.2k | 179.5k | 0.0k / 2.2k / 177.3k | $0.19 |
| review | spec/13-06 | spec-reviewer | — | 1 | 3 | 21.7k | 64.3k | 0.0k / 1.1k / 63.2k | $0.07 |
| review | spec/13-07 | spec-reviewer | — | 1 | 3 | 19.4k | 57.8k | 0.0k / 0.7k / 57.0k | $0.06 |
| review | quality/B1 | quality-reviewer | — | 1 | 5 | 40.4k | 191.1k | 0.0k / 3.1k / 188.0k | $0.19 |
| review | quality/B2 | quality-reviewer | — | 1 | 9 | 45.5k | 356.7k | 0.0k / 4.7k / 352.0k | $0.23 |
| review | quality/B3 | quality-reviewer | — | 1 | 2 | 34.8k | 69.6k | 0.0k / 1.5k / 68.1k | $0.13 |
| review | quality/B4 | quality-reviewer | — | 1 | 5 | 30.9k | 152.5k | 0.0k / 1.9k / 150.6k | $0.13 |
| review | quality/B2-skeptic | skeptic | — | 1 | 4 | 36.5k | 140.7k | 0.0k / 1.5k / 139.2k | $0.15 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 25.6k | 73.4k | 0.0k / 0.8k / 72.6k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.8k | 9.3k | 0.0k / 0.6k / 8.8k | $0.00 |

**Per role:** implementer 2.66M ($1.54) · spec-reviewer 596.3k ($0.71) · quality-reviewer 769.9k ($0.68) · skeptic 140.7k ($0.15) · fixer 73.4k ($0.09) · lesson-scribe 9.3k ($0.00)

**Chain total:** 4.25M tokens · $3.16 (notional on the Max plan) · 21 agent runs ·
active 0h 27m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 13-01/green | implementer | sonnet low | 1 | 1 | success | 25 | 268375 | 39.6k | 0.8 |
| 13-02/green | implementer | sonnet low | 1 | 1 | success | 24 | 520987 | 45.3k | 1.2 |
| 13-03/green | implementer | sonnet low | 1 | 1 | success | 36 | 520885 | 47.2k | 1.6 |
| 13-04/green | implementer | sonnet low | 1 | 1 | success | 26 | 323762 | 43.0k | 0.7 |
| 13-05/green | implementer | sonnet low | 1 | 1 | success | 15 | 469391 | 41.2k | 0.9 |
| 13-06/green | implementer | sonnet low | 1 | 1 | success | 13 | 378532 | 37.8k | 0.9 |
| 13-07/green | implementer | sonnet low | 1 | 1 | success | 7 | 177064 | 30.9k | 0.4 |
| review/spec/13-01 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 43166 | 21.5k | 0.3 |
| review/spec/13-02 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 88369 | 29.9k | 0.2 |
| review/spec/13-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 71785 | 24.5k | 0.3 |
| review/spec/13-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 91378 | 23.4k | 0.7 |
| review/spec/13-05 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 179513 | 45.2k | 0.3 |
| review/spec/13-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 64302 | 21.7k | 0.1 |
| review/spec/13-07 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 57776 | 19.4k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 191077 | 40.4k | 0.5 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 15 | 356714 | 45.5k | 0.7 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 3 | 69568 | 34.8k | 0.2 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 152536 | 30.9k | 0.5 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 140685 | 36.5k | 0.4 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 73432 | 25.6k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9342 | 8.8k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.4 | 0.1 |  |  |
| polish | 7 | 0 | 1.1 | 0.3 |  |  |
| check | 7 | 0 | 1.4 | 0.5 |  |  |
| chain-gate | 2 | 0 | 8.2 | 5.9 | 27 | 25 |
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
