---
tags: [chain-run]
topic: agentctl_legacy
chain: "07"
finished: 2026-11-05
cost_usd: 3.12
tokens_m: 3.50
tokens: 3495571
tokens_input: 260
tokens_output: 89832
tokens_cache_read: 2790247
tokens_cache_write: 615232
agent_runs: 26
opus_cost_usd: 0.00
review_cost_usd: 1.63
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 30.4
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 12.4
deferred_findings: 0
overrides: 0
---
# Chain 07 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 07-01 | red | test-writer | 2 | 1 | 8 | 37.1k | 278.5k | 0.0k / 3.4k / 275.0k | $0.17 |
| 07-01 | green | implementer | 1 | 1 | 3 | 36.2k | 100.4k | 0.0k / 1.3k / 99.0k | $0.13 |
| 07-02 | red | test-writer | 2 | 1 | 4 | 34.3k | 128.6k | 0.0k / 2.3k / 126.3k | $0.14 |
| 07-02 | green | implementer | 1 | 1 | 4 | 30.4k | 119.7k | 0.0k / 1.1k / 118.7k | $0.11 |
| 07-03 | red | test-writer | 2 | 1 | 6 | 38.7k | 209.4k | 0.0k / 4.3k / 205.1k | $0.18 |
| 07-03 | green | implementer | 1 | 1 | 4 | 35.5k | 132.9k | 0.0k / 1.3k / 131.5k | $0.13 |
| 07-04 | green | implementer | 1 | 1 | 5 | 30.4k | 144.2k | 0.0k / 1.7k / 142.4k | $0.12 |
| 07-05 | green | implementer | 1 | 1 | 6 | 37.4k | 203.5k | 0.0k / 2.2k / 201.2k | $0.16 |
| 07-06 | green | implementer | 1 | 1 | 6 | 33.5k | 185.2k | 0.0k / 2.7k / 182.5k | $0.15 |
| 07-07 | green | implementer | 1 | 1 | 7 | 35.8k | 223.3k | 0.0k / 3.2k / 220.1k | $0.16 |
| review | spec/07-01 | spec-reviewer | — | 1 | 4 | 24.6k | 94.9k | 0.0k / 1.6k / 93.3k | $0.09 |
| review | spec/07-02 | spec-reviewer | — | 1 | 5 | 24.8k | 113.7k | 0.0k / 1.4k / 112.3k | $0.10 |
| review | spec/07-03 | spec-reviewer | — | 1 | 8 | 43.4k | 275.2k | 0.0k / 5.0k / 270.2k | $0.22 |
| review | spec/07-04 | spec-reviewer | — | 1 | 6 | 33.5k | 169.2k | 0.0k / 2.1k / 167.2k | $0.14 |
| review | spec/07-05 | spec-reviewer | — | 1 | 7 | 28.1k | 175.5k | 0.0k / 2.5k / 173.0k | $0.13 |
| review | spec/07-06 | spec-reviewer | — | 1 | 4 | 31.2k | 105.8k | 0.0k / 2.0k / 103.9k | $0.12 |
| review | spec/07-07 | spec-reviewer | — | 1 | 4 | 26.4k | 91.3k | 0.0k / 1.5k / 89.8k | $0.10 |
| review | spec/07-03-skeptic | skeptic | — | 1 | 3 | 20.4k | 60.5k | 0.0k / 1.0k / 59.5k | $0.07 |
| review | spec/S1-fix | fixer | 1 | 1 | 7 | 33.3k | 203.2k | 0.0k / 4.8k / 198.4k | $0.17 |
| review | quality/B1 | quality-reviewer | — | 1 | 4 | 43.3k | 151.0k | 0.0k / 4.1k / 146.9k | $0.20 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 33.3k | 93.9k | 0.0k / 1.6k / 92.3k | $0.13 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 25.1k | 72.2k | 0.0k / 0.7k / 71.5k | $0.08 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 25.0k | 72.1k | 0.0k / 0.7k / 71.3k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.5k | 10.2k | 0.0k / 0.7k / 9.5k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 22.8k | 81.1k | 0.0k / 36.4k / 44.7k | $0.03 |

**Per role:** test-writer 616.5k ($0.49) · implementer 1.11M ($0.97) · spec-reviewer 1.03M ($0.90) · skeptic 154.4k ($0.20) · fixer 347.5k ($0.33) · quality-reviewer 151.0k ($0.20) · lesson-scribe 10.2k ($0.00) · scribe 81.1k ($0.03)

**Chain total:** 3.50M tokens · $3.12 (notional on the Max plan) · 26 agent runs ·
active 0h 30m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 07-01/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 278472 | 37.1k | 0.6 |
| 07-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 100377 | 36.2k | 0.2 |
| 07-02/red | test-writer | sonnet medium | 2 | 1 | success | 5 | 128630 | 34.3k | 0.4 |
| 07-02/green | implementer | sonnet low | 1 | 1 | success | 5 | 119725 | 30.4k | 0.4 |
| 07-03/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 209440 | 38.7k | 0.5 |
| 07-03/green | implementer | sonnet low | 1 | 1 | success | 7 | 132884 | 35.5k | 0.3 |
| 07-04/green | implementer | sonnet low | 1 | 1 | success | 6 | 144177 | 30.4k | 0.3 |
| 07-05/green | implementer | sonnet low | 1 | 1 | success | 8 | 203494 | 37.4k | 0.4 |
| 07-06/green | implementer | sonnet low | 1 | 1 | success | 8 | 185201 | 33.5k | 1.5 |
| 07-07/green | implementer | sonnet low | 1 | 1 | success | 10 | 223265 | 35.8k | 0.7 |
| review/spec/07-01 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 94925 | 24.6k | 0.2 |
| review/spec/07-02 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 113730 | 24.8k | 0.6 |
| review/spec/07-03 | spec-reviewer | sonnet high | 0 | 1 | success | 19 | 275207 | 43.4k | 0.9 |
| review/spec/07-04 | spec-reviewer | sonnet high | 0 | 1 | success | 12 | 169231 | 33.5k | 0.5 |
| review/spec/07-05 | spec-reviewer | sonnet high | 0 | 1 | success | 13 | 175511 | 28.1k | 0.6 |
| review/spec/07-06 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 105829 | 31.2k | 0.4 |
| review/spec/07-07 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 91316 | 26.4k | 0.2 |
| review/spec/07-03-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 60514 | 20.4k | 0.3 |
| review/spec/S1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 203243 | 33.3k | 0.7 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 150975 | 43.3k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 93855 | 33.3k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 72210 | 25.1k | 0.2 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 72065 | 25.0k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10196 | 9.5k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 41058 | 22.8k | 1.0 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 40041 | 21.8k | 1.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 3 | 0 | 0.0 | 0.0 |  |  |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.1 |  |  |
| check | 7 | 0 | 0.5 | 0.3 |  |  |
| chain-gate | 3 | 0 | 10.5 | 6.0 | 28 | 50 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 3 | 0 | 0.1 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 1 | 0 | 1 | 0 |
| quality | 2 | 0 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
