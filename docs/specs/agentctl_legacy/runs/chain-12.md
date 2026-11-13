---
tags: [chain-run]
topic: agentctl_legacy
chain: "12"
finished: 2026-11-06
cost_usd: 5.55
tokens_m: 5.97
tokens: 5972642
tokens_input: 436
tokens_output: 123760
tokens_cache_read: 4777673
tokens_cache_write: 1070773
agent_runs: 44
opus_cost_usd: 0.00
review_cost_usd: 4.27
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 33.8
halted_minutes: 0.0
slept_minutes: 183.4
gate_minutes: 10.7
deferred_findings: 0
overrides: 0
---
# Chain 12 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 12-01 | green | implementer | 1 | 1 | 6 | 37.3k | 198.9k | 0.0k / 3.9k / 195.1k | $0.17 |
| 12-02 | green | implementer | 1 | 1 | 5 | 37.7k | 171.3k | 0.0k / 1.7k / 169.6k | $0.15 |
| 12-03 | green | implementer | 1 | 1 | 11 | 39.9k | 394.2k | 0.0k / 4.8k / 389.4k | $0.21 |
| 12-04 | red | test-writer | 2 | 1 | 5 | 32.5k | 154.8k | 0.0k / 1.6k / 153.2k | $0.14 |
| 12-04 | green | implementer | 1 | 1 | 4 | 32.1k | 122.4k | 0.0k / 0.9k / 121.5k | $0.12 |
| 12-05 | green | implementer | 1 | 1 | 5 | 32.0k | 154.8k | 0.0k / 1.4k / 153.4k | $0.12 |
| 12-06 | green | implementer | 1 | 1 | 9 | 35.9k | 301.9k | 0.0k / 2.6k / 299.3k | $0.17 |
| 12-07 | green | implementer | 1 | 1 | 7 | 37.7k | 232.1k | 0.0k / 3.4k / 228.6k | $0.17 |
| review | spec/12-01 | spec-reviewer | — | 1 | 3 | 28.8k | 75.0k | 0.0k / 0.9k / 74.1k | $0.10 |
| review | spec/12-02 | spec-reviewer | — | 1 | 5 | 27.1k | 120.5k | 0.0k / 1.2k / 119.2k | $0.10 |
| review | spec/12-03 | spec-reviewer | — | 1 | 5 | 25.2k | 113.5k | 0.0k / 1.3k / 112.1k | $0.10 |
| review | spec/12-04 | spec-reviewer | — | 1 | 4 | 24.3k | 89.2k | 0.0k / 0.9k / 88.2k | $0.09 |
| review | spec/12-05 | spec-reviewer | — | 1 | 3 | 26.0k | 75.5k | 0.0k / 0.9k / 74.5k | $0.09 |
| review | spec/12-06 | spec-reviewer | — | 1 | 6 | 46.3k | 258.9k | 0.0k / 1.4k / 257.4k | $0.19 |
| review | spec/12-07 | spec-reviewer | — | 1 | 3 | 20.8k | 61.7k | 0.0k / 1.1k / 60.6k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 45.9k | 245.3k | 0.0k / 5.8k / 239.5k | $0.23 |
| review | quality/B2 | quality-reviewer | — | 1 | 6 | 40.9k | 230.5k | 0.0k / 4.8k / 225.7k | $0.20 |
| review | quality/B3 | quality-reviewer | — | 1 | 3 | 31.5k | 80.5k | 0.0k / 3.1k / 77.3k | $0.13 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 39.1k | 111.6k | 0.0k / 2.3k / 109.3k | $0.19 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 36.1k | 103.1k | 0.0k / 2.5k / 100.6k | $0.15 |
| review | quality/B3-skeptic | skeptic | — | 1 | 6 | 28.2k | 155.7k | 0.0k / 2.4k / 153.3k | $0.12 |
| review | quality/B3-skeptic-2 | skeptic | — | 2 | 3 | 22.9k | 43.8k | 0.0k / 0.6k / 43.2k | $0.10 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 27.6k | 106.3k | 0.0k / 1.0k / 105.3k | $0.13 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 27.1k | 78.1k | 0.0k / 0.7k / 77.4k | $0.09 |
| review | quality/Q3-fix | fixer | 1 | 1 | 14 | 60.5k | 601.4k | 0.0k / 14.0k / 587.4k | $0.41 |
| review | quality/Q4-fix | fixer | 1 | 1 | 4 | 32.0k | 116.8k | 0.0k / 3.0k / 113.8k | $0.14 |
| review | quality/Q5-fix | fixer | 1 | 1 | 4 | 26.7k | 102.6k | 0.0k / 1.2k / 101.5k | $0.10 |
| review | quality/Q6-fix | fixer | 1 | 1 | 4 | 27.7k | 106.6k | 0.0k / 1.0k / 105.6k | $0.10 |
| review | quality/Q7-fix | fixer | 1 | 1 | 3 | 27.4k | 78.7k | 0.0k / 0.7k / 78.0k | $0.09 |
| review | quality/Q8-fix | fixer | 1 | 1 | 6 | 29.6k | 163.2k | 0.0k / 1.9k / 161.3k | $0.12 |
| review | quality/Q9-fix | fixer | 1 | 1 | 7 | 59.4k | 309.1k | 0.0k / 14.3k / 294.8k | $0.37 |
| review | quality/Q10-fix | fixer | 1 | 1 | 3 | 28.1k | 80.3k | 0.0k / 1.0k / 79.2k | $0.10 |
| review | quality/Q11-fix | fixer | 1 | 1 | 3 | 27.1k | 78.1k | 0.0k / 0.9k / 77.2k | $0.09 |
| review | quality/Q12-fix | fixer | 1 | 1 | 3 | 27.3k | 78.5k | 0.0k / 0.9k / 77.5k | $0.09 |
| review | quality/Q13-fix | fixer | 1 | 1 | 3 | 26.9k | 77.5k | 0.0k / 0.7k / 76.8k | $0.09 |
| review | quality/Q14-fix | fixer | 1 | 1 | 3 | 27.0k | 77.9k | 0.0k / 0.8k / 77.1k | $0.09 |
| review | quality/Q15-fix | fixer | 1 | 1 | 3 | 27.0k | 77.8k | 0.0k / 0.8k / 77.0k | $0.09 |
| review | quality/Q16-fix | fixer | 1 | 1 | 4 | 28.4k | 108.5k | 0.0k / 1.1k / 107.4k | $0.10 |
| review | quality/Q17-fix | fixer | 1 | 1 | 3 | 27.4k | 78.6k | 0.0k / 0.9k / 77.7k | $0.09 |
| review | quality/Q18-fix | fixer | 1 | 1 | 3 | 27.1k | 78.1k | 0.0k / 0.8k / 77.2k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 12.5k | 13.9k | 0.0k / 1.5k / 12.5k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 22.3k | 65.5k | 0.0k / 26.8k / 38.7k | $0.02 |

**Per role:** implementer 1.58M ($1.12) · test-writer 154.8k ($0.14) · spec-reviewer 794.1k ($0.74) · quality-reviewer 556.3k ($0.57) · skeptic 414.2k ($0.56) · fixer 2.40M ($2.40) · lesson-scribe 13.9k ($0.00) · scribe 65.5k ($0.02)

**Chain total:** 5.97M tokens · $5.55 (notional on the Max plan) · 44 agent runs ·
active 0h 33m · halted 0h 0m · slept on usage limits 3h 3m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 12-01/green | implementer | sonnet low | 1 | 1 | success | 19 | 198937 | 37.3k | 0.6 |
| 12-02/green | implementer | sonnet low | 1 | 1 | success | 7 | 171305 | 37.7k | 0.4 |
| 12-03/green | implementer | sonnet low | 1 | 1 | success | 15 | 394175 | 39.9k | 0.8 |
| 12-04/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 154818 | 32.5k | 0.3 |
| 12-04/green | implementer | sonnet low | 1 | 1 | success | 6 | 122429 | 32.1k | 0.2 |
| 12-05/green | implementer | sonnet low | 1 | 1 | success | 6 | 154807 | 32.0k | 0.3 |
| 12-06/green | implementer | sonnet low | 1 | 1 | success | 10 | 301895 | 35.9k | 0.5 |
| 12-07/green | implementer | sonnet low | 1 | 1 | success | 16 | 232053 | 37.7k | 0.6 |
| review/spec/12-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 74976 | 28.8k | 0.1 |
| review/spec/12-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 120474 | 27.1k | 0.2 |
| review/spec/12-03 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 113454 | 25.2k | 0.2 |
| review/spec/12-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 89165 | 24.3k | 0.2 |
| review/spec/12-05 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 75453 | 26.0k | 0.1 |
| review/spec/12-06 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 258861 | 46.3k | 0.2 |
| review/spec/12-07 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 61743 | 20.8k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 245313 | 45.9k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 230480 | 40.9k | 0.6 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 80470 | 31.5k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 111566 | 39.1k | 0.3 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 103142 | 36.1k | 0.3 |
| review/quality/B3-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 155676 | 28.2k | 0.3 |
| review/quality/B3-skeptic-2 | skeptic | sonnet medium | 0 | 1 | success | 1 | 0 | — | 0.0 |
| review/quality/B3-skeptic-2 | skeptic | sonnet medium | 0 | 1 | success | 3 | 43793 | 22.9k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 6 | 106290 | 27.6k | 0.3 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 78123 | 27.1k | 0.1 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 50 | 601436 | 60.5k | 1.8 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 11 | 116801 | 32.0k | 0.4 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 5 | 102624 | 26.7k | 0.2 |
| review/quality/Q6-fix | fixer | sonnet low | 1 | 1 | success | 6 | 106587 | 27.7k | 0.3 |
| review/quality/Q7-fix | fixer | sonnet low | 1 | 1 | success | 5 | 78735 | 27.4k | 0.2 |
| review/quality/Q8-fix | fixer | sonnet low | 1 | 1 | success | 9 | 163222 | 29.6k | 0.3 |
| review/quality/Q9-fix | fixer | sonnet low | 1 | 1 | success | 44 | 309079 | 59.4k | 1.3 |
| review/quality/Q10-fix | fixer | sonnet low | 1 | 1 | success | 4 | 80250 | 28.1k | 0.4 |
| review/quality/Q11-fix | fixer | sonnet low | 1 | 1 | success | 5 | 78086 | 27.1k | 0.2 |
| review/quality/Q12-fix | fixer | sonnet low | 1 | 1 | success | 5 | 78460 | 27.3k | 0.3 |
| review/quality/Q13-fix | fixer | sonnet low | 1 | 1 | success | 5 | 77545 | 26.9k | 0.2 |
| review/quality/Q14-fix | fixer | sonnet low | 1 | 1 | success | 5 | 77885 | 27.0k | 0.2 |
| review/quality/Q15-fix | fixer | sonnet low | 1 | 1 | success | 5 | 77838 | 27.0k | 0.2 |
| review/quality/Q16-fix | fixer | sonnet low | 1 | 1 | success | 7 | 108543 | 28.4k | 0.3 |
| review/quality/Q17-fix | fixer | sonnet low | 1 | 1 | success | 5 | 78585 | 27.4k | 0.3 |
| review/quality/Q18-fix | fixer | sonnet low | 1 | 1 | success | 5 | 78069 | 27.1k | 0.5 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 13950 | 12.5k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 26730 | 16.5k | 0.5 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 38819 | 22.3k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.1 |  |  |
| check | 7 | 0 | 0.7 | 0.4 |  |  |
| red | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 8.1 | 5.9 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 18 | 0 | 0.7 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 18 | 0 | 18 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
