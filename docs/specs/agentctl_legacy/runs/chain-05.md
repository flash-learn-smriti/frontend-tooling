---
tags: [chain-run]
topic: agentctl_legacy
chain: "05"
finished: 2026-11-05
cost_usd: 2.29
tokens_m: 2.55
tokens: 2551885
tokens_input: 200
tokens_output: 52504
tokens_cache_read: 2045987
tokens_cache_write: 453194
agent_runs: 19
opus_cost_usd: 0.00
review_cost_usd: 1.20
gate_failures: 0
halts: 0
max_rung: 1
runs: 1
active_minutes: 23.1
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 9.6
deferred_findings: 0
overrides: 0
---
# Chain 05 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 05-01 | green | implementer | 1 | 1 | 4 | 37.2k | 133.9k | 0.0k / 2.3k / 131.6k | $0.15 |
| 05-02 | green | implementer | 1 | 1 | 7 | 33.1k | 213.1k | 0.0k / 2.2k / 210.9k | $0.14 |
| 05-03 | green | implementer | 1 | 1 | 7 | 34.3k | 218.9k | 0.0k / 3.7k / 215.2k | $0.16 |
| 05-04 | green | implementer | 1 | 1 | 8 | 38.8k | 267.6k | 0.0k / 4.7k / 262.9k | $0.19 |
| 05-05 | green | implementer | 1 | 1 | 4 | 35.8k | 127.9k | 0.0k / 2.3k / 125.5k | $0.15 |
| 05-06 | green | implementer | 1 | 1 | 6 | 33.8k | 186.3k | 0.0k / 2.5k / 183.8k | $0.14 |
| 05-07 | green | implementer | 1 | 1 | 4 | 35.0k | 124.1k | 0.0k / 1.4k / 122.7k | $0.13 |
| review | spec/05-01 | spec-reviewer | — | 1 | 3 | 24.6k | 67.6k | 0.0k / 1.8k / 65.8k | $0.09 |
| review | spec/05-02 | spec-reviewer | — | 1 | 5 | 31.9k | 131.1k | 0.0k / 1.8k / 129.4k | $0.13 |
| review | spec/05-03 | spec-reviewer | — | 1 | 3 | 24.2k | 68.8k | 0.0k / 0.9k / 67.9k | $0.08 |
| review | spec/05-04 | spec-reviewer | — | 1 | 5 | 31.7k | 135.7k | 0.0k / 1.4k / 134.3k | $0.12 |
| review | spec/05-05 | spec-reviewer | — | 1 | 5 | 27.9k | 120.3k | 0.0k / 1.8k / 118.5k | $0.11 |
| review | spec/05-06 | spec-reviewer | — | 1 | 3 | 27.0k | 71.4k | 0.0k / 0.8k / 70.6k | $0.09 |
| review | spec/05-07 | spec-reviewer | — | 1 | 3 | 25.3k | 69.5k | 0.0k / 0.8k / 68.7k | $0.09 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 46.0k | 283.9k | 0.0k / 3.8k / 280.1k | $0.22 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 36.3k | 101.0k | 0.0k / 1.0k / 100.0k | $0.14 |
| review | quality/Q1-fix | fixer | 1 | 1 | 7 | 29.0k | 182.2k | 0.0k / 2.3k / 179.9k | $0.12 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.9k | 9.5k | 0.0k / 0.6k / 8.9k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 22.7k | 39.2k | 0.0k / 16.5k / 22.7k | $0.01 |

**Per role:** implementer 1.27M ($1.07) · spec-reviewer 664.3k ($0.72) · quality-reviewer 283.9k ($0.22) · skeptic 101.0k ($0.14) · fixer 182.2k ($0.12) · lesson-scribe 9.5k ($0.00) · scribe 39.2k ($0.01)

**Chain total:** 2.55M tokens · $2.29 (notional on the Max plan) · 19 agent runs ·
active 0h 23m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 05-01/green | implementer | sonnet low | 1 | 1 | success | 7 | 133907 | 37.2k | 0.3 |
| 05-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 213120 | 33.1k | 1.0 |
| 05-03/green | implementer | sonnet low | 1 | 1 | success | 18 | 218891 | 34.3k | 0.5 |
| 05-04/green | implementer | sonnet low | 1 | 1 | success | 20 | 267610 | 38.8k | 0.9 |
| 05-05/green | implementer | sonnet low | 1 | 1 | success | 8 | 127852 | 35.8k | 0.4 |
| 05-06/green | implementer | sonnet low | 1 | 1 | success | 12 | 186273 | 33.8k | 0.5 |
| 05-07/green | implementer | sonnet low | 1 | 1 | success | 6 | 124136 | 35.0k | 0.3 |
| review/spec/05-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 67617 | 24.6k | 0.5 |
| review/spec/05-02 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 131137 | 31.9k | 0.4 |
| review/spec/05-03 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 68778 | 24.2k | 0.3 |
| review/spec/05-04 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 135660 | 31.7k | 0.5 |
| review/spec/05-05 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 120272 | 27.9k | 0.3 |
| review/spec/05-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 71354 | 27.0k | 0.1 |
| review/spec/05-07 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 69493 | 25.3k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 15 | 283941 | 46.0k | 0.7 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 100993 | 36.3k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 182201 | 29.0k | 0.7 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9474 | 8.9k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 39176 | 22.7k | 1.0 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.7 | 0.1 |  |  |
| check | 7 | 0 | 0.1 | 0.0 |  |  |
| chain-gate | 2 | 0 | 8.3 | 6.0 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.1 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 0 | 1 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
