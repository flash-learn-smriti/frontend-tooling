---
tags: [chain-run]
topic: agentctl_dep
chain: "02"
finished: 2026-10-22
cost_usd: 4.90
tokens_m: 6.05
tokens: 6054699
tokens_input: 396
tokens_output: 109682
tokens_cache_read: 5055304
tokens_cache_write: 889317
agent_runs: 35
opus_cost_usd: 0.00
review_cost_usd: 2.03
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 38.2
halted_minutes: 0.0
slept_minutes: 158.7
gate_minutes: 14.0
deferred_findings: 0
overrides: 0
---
# Chain 02 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 02-01 | red | test-writer | 2 | 1 | 11 | 37.8k | 361.1k | 0.0k / 4.6k / 356.5k | $0.20 |
| 02-01 | green | implementer | 1 | 1 | 9 | 39.2k | 309.6k | 0.0k / 3.7k / 305.9k | $0.19 |
| 02-02 | red | test-writer | 2 | 1 | 7 | 37.6k | 220.7k | 0.0k / 6.3k / 214.4k | $0.20 |
| 02-02 | green | implementer | 1 | 1 | 6 | 36.7k | 204.1k | 0.0k / 4.1k / 200.0k | $0.17 |
| 02-03 | red | test-writer | 2 | 1 | 7 | 37.9k | 236.2k | 0.0k / 5.6k / 230.5k | $0.19 |
| 02-03 | green | implementer | 1 | 1 | 7 | 37.5k | 241.3k | 0.0k / 3.2k / 238.0k | $0.17 |
| 02-04 | red | test-writer | 2 | 1 | 7 | 36.6k | 223.7k | 0.0k / 4.1k / 219.6k | $0.17 |
| 02-04 | green | implementer | 1 | 1 | 7 | 33.2k | 218.3k | 0.0k / 1.8k / 216.4k | $0.14 |
| 02-05 | red | test-writer | 2 | 1 | 8 | 46.1k | 312.8k | 0.0k / 6.2k / 306.6k | $0.24 |
| 02-05 | green | implementer | 1 | 1 | 9 | 39.2k | 309.2k | 0.0k / 4.0k / 305.1k | $0.19 |
| 02-06 | red | test-writer | 2 | 1 | 11 | 43.5k | 406.1k | 0.0k / 6.6k / 399.4k | $0.24 |
| 02-06 | green | implementer | 1 | 1 | 4 | 28.8k | 111.6k | 0.0k / 1.0k / 110.6k | $0.10 |
| 02-07 | red | test-writer | 2 | 1 | 8 | 47.3k | 328.9k | 0.0k / 3.7k / 325.2k | $0.22 |
| 02-07 | green | implementer | 1 | 1 | 4 | 38.5k | 147.7k | 0.0k / 0.8k / 146.8k | $0.14 |
| 02-08 | red | test-writer | 2 | 1 | 7 | 35.6k | 218.0k | 0.0k / 2.7k / 215.2k | $0.15 |
| 02-08 | green | implementer | 1 | 1 | 4 | 31.7k | 121.2k | 0.0k / 0.8k / 120.4k | $0.11 |
| review | spec/02-01 | spec-reviewer | — | 1 | 6 | 27.6k | 148.8k | 0.0k / 2.0k / 146.8k | $0.12 |
| review | spec/02-02 | spec-reviewer | — | 1 | 6 | 27.7k | 143.0k | 0.0k / 1.8k / 141.2k | $0.11 |
| review | spec/02-03 | spec-reviewer | — | 1 | 6 | 27.7k | 149.4k | 0.0k / 2.4k / 147.0k | $0.12 |
| review | spec/02-04 | spec-reviewer | — | 1 | 3 | 23.3k | 61.9k | 0.0k / 1.0k / 60.9k | $0.08 |
| review | spec/02-05 | spec-reviewer | — | 1 | 5 | 28.7k | 119.2k | 0.0k / 1.7k / 117.5k | $0.11 |
| review | spec/02-06 | spec-reviewer | — | 1 | 3 | 23.4k | 65.7k | 0.0k / 0.6k / 65.1k | $0.08 |
| review | spec/02-07 | spec-reviewer | — | 1 | 5 | 26.1k | 110.7k | 0.0k / 1.2k / 109.5k | $0.10 |
| review | spec/02-08 | spec-reviewer | — | 1 | 4 | 24.9k | 88.8k | 0.0k / 1.6k / 87.2k | $0.10 |
| review | spec/02-03-skeptic | skeptic | — | 1 | 5 | 25.7k | 106.4k | 0.0k / 1.6k / 104.8k | $0.13 |
| review | spec/S1-fix | fixer | 1 | 1 | 5 | 28.5k | 134.5k | 0.0k / 1.6k / 132.8k | $0.12 |
| review | quality/B1 | quality-reviewer | — | 1 | 4 | 44.3k | 155.3k | 0.0k / 4.9k / 150.4k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 8 | 26.2k | 173.0k | 0.0k / 3.0k / 170.0k | $0.12 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 32.6k | 97.0k | 0.0k / 0.9k / 96.1k | $0.12 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 20.0k | 54.0k | 0.0k / 0.6k / 53.4k | $0.06 |
| review | quality/Q1-fix | fixer | 1 | 1 | 9 | 42.1k | 306.7k | 0.0k / 7.7k / 299.0k | $0.24 |
| review | quality/Q2-fix | fixer | 1 | 2 | 6 | 26.9k | 124.5k | 0.0k / 1.5k / 123.0k | $0.20 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.2k | 10.2k | 0.0k / 0.9k / 9.2k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 20.1k | 35.4k | 0.0k / 15.3k / 20.1k | $0.01 |

**Per role:** test-writer 2.31M ($1.62) · implementer 1.66M ($1.23) · spec-reviewer 887.5k ($0.82) · skeptic 257.4k ($0.31) · fixer 565.7k ($0.57) · quality-reviewer 328.3k ($0.33) · lesson-scribe 10.2k ($0.00) · scribe 35.4k ($0.01)

**Chain total:** 6.05M tokens · $4.90 (notional on the Max plan) · 35 agent runs ·
active 0h 38m · halted 0h 0m · slept on usage limits 2h 38m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 02-01/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 361100 | 37.8k | 2.5 |
| 02-01/green | implementer | sonnet low | 1 | 1 | success | 11 | 309640 | 39.2k | 0.7 |
| 02-02/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 220703 | 37.6k | 0.7 |
| 02-02/green | implementer | sonnet low | 1 | 1 | success | 10 | 204086 | 36.7k | 0.5 |
| 02-03/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 236208 | 37.9k | 0.7 |
| 02-03/green | implementer | sonnet low | 1 | 1 | success | 9 | 241270 | 37.5k | 0.4 |
| 02-04/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 223652 | 36.6k | 0.6 |
| 02-04/green | implementer | sonnet low | 1 | 1 | success | 9 | 218254 | 33.2k | 0.5 |
| 02-05/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 312802 | 46.1k | 0.8 |
| 02-05/green | implementer | sonnet low | 1 | 1 | success | 13 | 309173 | 39.2k | 0.6 |
| 02-06/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 406060 | 43.5k | 1.1 |
| 02-06/green | implementer | sonnet low | 1 | 1 | success | 5 | 111635 | 28.8k | 0.3 |
| 02-07/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 328905 | 47.3k | 1.0 |
| 02-07/green | implementer | sonnet low | 1 | 1 | success | 6 | 147650 | 38.5k | 0.7 |
| 02-08/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 217952 | 35.6k | 0.5 |
| 02-08/green | implementer | sonnet low | 1 | 1 | success | 6 | 121199 | 31.7k | 0.3 |
| review/spec/02-01 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 148761 | 27.6k | 0.3 |
| review/spec/02-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 143019 | 27.7k | 0.3 |
| review/spec/02-03 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 149448 | 27.7k | 0.3 |
| review/spec/02-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 61915 | 23.3k | 0.1 |
| review/spec/02-05 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 119189 | 28.7k | 0.3 |
| review/spec/02-06 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 65679 | 23.4k | 0.2 |
| review/spec/02-07 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 110727 | 26.1k | 0.2 |
| review/spec/02-08 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 88758 | 24.9k | 0.3 |
| review/spec/02-03-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 106384 | 25.7k | 0.4 |
| review/spec/S1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 134457 | 28.5k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 155307 | 44.3k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 12 | 172993 | 26.2k | 0.7 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 96980 | 32.6k | 0.2 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 54043 | 20.0k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 23 | 306689 | 42.1k | 1.1 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 50703 | 26.9k | 0.3 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 4 | 73847 | 25.2k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10154 | 9.2k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 35357 | 20.1k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 8 | 0 | 0.1 | 0.1 |  |  |
| green | 8 | 0 | 0.6 | 0.3 |  |  |
| polish | 8 | 0 | 0.8 | 0.2 |  |  |
| check | 8 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 3 | 0 | 12.3 | 6.3 | 27 | 48 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 3 | 0 | 0.1 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 1 | 0 | 1 | 0 |
| quality | 2 | 0 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
