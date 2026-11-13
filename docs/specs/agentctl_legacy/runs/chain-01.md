---
tags: [chain-run]
topic: agentctl_legacy
chain: "01"
finished: 2026-11-05
cost_usd: 3.96
tokens_m: 4.53
tokens: 4528429
tokens_input: 274
tokens_output: 138377
tokens_cache_read: 3624386
tokens_cache_write: 765392
agent_runs: 27
opus_cost_usd: 0.00
review_cost_usd: 2.87
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 31.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 13.5
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 3 | 31.7k | 90.1k | 0.0k / 1.5k / 88.6k | $0.15 |
| 01-01 | green | implementer | 1 | 1 | 3 | 33.5k | 95.6k | 0.0k / 1.0k / 94.6k | $0.15 |
| 01-02 | green | implementer | 1 | 1 | 13 | 61.6k | 610.1k | 0.0k / 12.7k / 597.5k | $0.40 |
| 01-03 | green | implementer | 1 | 1 | 15 | 41.5k | 545.2k | 0.0k / 5.3k / 539.8k | $0.24 |
| 01-04 | green | implementer | 1 | 1 | 4 | 30.8k | 119.9k | 0.0k / 1.2k / 118.7k | $0.11 |
| review | spec/01-01 | spec-reviewer | — | 1 | 2 | 24.4k | 44.3k | 0.0k / 0.7k / 43.6k | $0.11 |
| review | spec/01-02 | spec-reviewer | — | 1 | 6 | 28.0k | 154.4k | 0.0k / 2.4k / 152.0k | $0.12 |
| review | spec/01-03 | spec-reviewer | — | 1 | 7 | 36.5k | 210.6k | 0.0k / 2.5k / 208.1k | $0.16 |
| review | spec/01-04 | spec-reviewer | — | 1 | 2 | 23.1k | 45.3k | 0.0k / 0.4k / 44.8k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 50.0k | 240.2k | 0.0k / 4.2k / 236.0k | $0.24 |
| review | quality/B2 | quality-reviewer | — | 1 | 3 | 39.4k | 113.7k | 0.0k / 3.8k / 109.8k | $0.18 |
| review | quality/B3 | quality-reviewer | — | 1 | 4 | 38.1k | 145.5k | 0.0k / 2.7k / 142.8k | $0.16 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 39.3k | 146.8k | 0.0k / 2.1k / 144.7k | $0.19 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 38.1k | 109.1k | 0.0k / 1.3k / 107.7k | $0.15 |
| review | quality/B3-skeptic | skeptic | — | 1 | 3 | 37.4k | 107.1k | 0.0k / 1.3k / 105.8k | $0.14 |
| review | quality/Q1-fix | fixer | 1 | 1 | 9 | 45.2k | 334.3k | 0.0k / 6.7k / 327.5k | $0.26 |
| review | quality/Q2-fix | fixer | 1 | 1 | 13 | 53.6k | 503.2k | 0.0k / 11.9k / 491.3k | $0.35 |
| review | quality/Q3-fix | fixer | 1 | 1 | 12 | 59.3k | 504.8k | 0.0k / 15.5k / 489.3k | $0.41 |
| review | quality/Q4-fix | fixer | 1 | 1 | 2 | 24.3k | 48.8k | 0.0k / 0.7k / 48.1k | $0.08 |
| review | quality/Q5-fix | fixer | 1 | 1 | 3 | 27.2k | 75.8k | 0.0k / 0.9k / 74.9k | $0.09 |
| review | quality/Q6-fix | fixer | 1 | 1 | 3 | 26.4k | 76.8k | 0.0k / 0.6k / 76.1k | $0.09 |
| review | quality/Q7-fix | fixer | 1 | 1 | 2 | 25.2k | 50.5k | 0.0k / 1.2k / 49.4k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 2 | 13.8k | 28.4k | 0.0k / 2.7k / 25.6k | $0.00 |
| wrapup | lessons-merge | scribe | — | 4 | 4 | 22.7k | 128.1k | 0.0k / 55.2k / 72.9k | $0.04 |

**Per role:** test-writer 90.1k ($0.15) · implementer 1.37M ($0.90) · spec-reviewer 454.5k ($0.46) · quality-reviewer 499.4k ($0.58) · skeptic 363.0k ($0.48) · fixer 1.59M ($1.35) · lesson-scribe 28.4k ($0.00) · scribe 128.1k ($0.04)

**Chain total:** 4.53M tokens · $3.96 (notional on the Max plan) · 27 agent runs ·
active 0h 31m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 90110 | 31.7k | 0.3 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 95636 | 33.5k | 0.2 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 43 | 610144 | 61.6k | 1.3 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 18 | 545159 | 41.5k | 0.9 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 119888 | 30.8k | 0.2 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 44266 | 24.4k | 0.1 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 154351 | 28.0k | 0.3 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 16 | 210614 | 36.5k | 0.4 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 45263 | 23.1k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 12 | 240208 | 50.0k | 0.5 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 113673 | 39.4k | 0.5 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 145539 | 38.1k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 146819 | 39.3k | 0.3 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 109067 | 38.1k | 0.2 |
| review/quality/B3-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 107088 | 37.4k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 31 | 334272 | 45.2k | 0.8 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 48 | 503181 | 53.6k | 1.4 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 47 | 504840 | 59.3k | 1.6 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 3 | 48766 | 24.3k | 0.1 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 5 | 75798 | 27.2k | 0.2 |
| review/quality/Q6-fix | fixer | sonnet low | 1 | 1 | success | 4 | 76775 | 26.4k | 0.1 |
| review/quality/Q7-fix | fixer | sonnet low | 1 | 1 | success | 3 | 50546 | 25.2k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 3 | 28366 | 13.8k | 0.2 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 28273 | 16.4k | 0.9 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 40881 | 22.7k | 1.0 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 35919 | 21.2k | 0.8 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 22987 | 12.6k | 0.6 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 1 | 0 | 0.0 | 0.0 |  |  |
| green | 4 | 0 | 0.2 | 0.1 |  |  |
| polish | 4 | 0 | 0.7 | 0.3 |  |  |
| check | 4 | 0 | 1.2 | 0.6 |  |  |
| chain-gate | 2 | 0 | 11.3 | 9.0 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 7 | 0 | 0.1 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 7 | 0 | 7 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
