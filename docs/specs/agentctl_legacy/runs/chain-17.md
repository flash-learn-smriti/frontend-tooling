---
tags: [chain-run]
topic: agentctl_legacy
chain: "17"
finished: 2026-11-07
cost_usd: 6.34
tokens_m: 7.24
tokens: 7239224
tokens_input: 562
tokens_output: 130300
tokens_cache_read: 5863934
tokens_cache_write: 1244428
agent_runs: 55
opus_cost_usd: 0.00
review_cost_usd: 4.81
gate_failures: 0
halts: 0
max_rung: 1
runs: 1
active_minutes: 37.5
halted_minutes: 0.0
slept_minutes: 138.2
gate_minutes: 12.7
deferred_findings: 0
overrides: 0
---
# Chain 17 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 17-01 | green | implementer | 1 | 1 | 5 | 27.8k | 134.2k | 0.0k / 1.3k / 132.8k | $0.13 |
| 17-02 | green | implementer | 1 | 1 | 6 | 29.0k | 164.4k | 0.0k / 1.8k / 162.6k | $0.12 |
| 17-03 | green | implementer | 1 | 1 | 14 | 37.7k | 453.4k | 0.0k / 4.2k / 449.1k | $0.20 |
| 17-04 | green | implementer | 1 | 1 | 10 | 46.6k | 342.6k | 0.0k / 7.8k / 334.8k | $0.26 |
| 17-05 | green | implementer | 1 | 1 | 13 | 47.3k | 460.1k | 0.0k / 7.0k / 453.1k | $0.27 |
| 17-06 | green | implementer | 1 | 1 | 14 | 36.7k | 447.4k | 0.0k / 3.9k / 443.5k | $0.20 |
| 17-07 | green | implementer | 1 | 1 | 20 | 49.7k | 742.7k | 0.0k / 7.7k / 735.0k | $0.31 |
| review | spec/17-01 | spec-reviewer | — | 1 | 3 | 22.4k | 62.0k | 0.0k / 0.8k / 61.2k | $0.08 |
| review | spec/17-02 | spec-reviewer | — | 1 | 3 | 21.2k | 61.5k | 0.0k / 1.1k / 60.4k | $0.07 |
| review | spec/17-03 | spec-reviewer | — | 1 | 4 | 47.0k | 172.7k | 0.0k / 1.4k / 171.2k | $0.19 |
| review | spec/17-04 | spec-reviewer | — | 1 | 3 | 25.5k | 73.7k | 0.0k / 1.3k / 72.4k | $0.09 |
| review | spec/17-05 | spec-reviewer | — | 1 | 3 | 26.7k | 73.1k | 0.0k / 1.2k / 71.9k | $0.10 |
| review | spec/17-06 | spec-reviewer | — | 1 | 4 | 47.8k | 181.2k | 0.0k / 1.4k / 179.7k | $0.19 |
| review | spec/17-07 | spec-reviewer | — | 1 | 4 | 31.2k | 116.8k | 0.0k / 2.1k / 114.7k | $0.13 |
| review | quality/B1 | quality-reviewer | — | 1 | 4 | 40.0k | 151.4k | 0.0k / 3.7k / 147.7k | $0.18 |
| review | quality/B2 | quality-reviewer | — | 1 | 3 | 38.0k | 113.4k | 0.0k / 4.2k / 109.3k | $0.17 |
| review | quality/B3 | quality-reviewer | — | 1 | 7 | 44.7k | 284.6k | 0.0k / 4.7k / 279.9k | $0.22 |
| review | quality/B4 | quality-reviewer | — | 1 | 5 | 45.7k | 203.4k | 0.0k / 4.3k / 199.0k | $0.21 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 36.3k | 141.1k | 0.0k / 1.7k / 139.4k | $0.17 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 38.6k | 110.3k | 0.0k / 2.2k / 108.1k | $0.16 |
| review | quality/B3-skeptic | skeptic | — | 1 | 3 | 37.1k | 107.6k | 0.0k / 2.1k / 105.5k | $0.15 |
| review | quality/B4-skeptic | skeptic | — | 1 | 5 | 38.1k | 182.2k | 0.0k / 2.1k / 180.1k | $0.16 |
| review | quality/B4-skeptic-2 | skeptic | — | 1 | 3 | 37.5k | 106.9k | 0.0k / 1.4k / 105.5k | $0.15 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 23.2k | 66.6k | 0.0k / 0.7k / 65.9k | $0.10 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 23.4k | 67.0k | 0.0k / 0.8k / 66.2k | $0.08 |
| review | quality/Q3-fix | fixer | 1 | 1 | 3 | 23.3k | 66.7k | 0.0k / 0.7k / 66.0k | $0.07 |
| review | quality/Q4-fix | fixer | 1 | 1 | 3 | 24.1k | 68.4k | 0.0k / 1.2k / 67.2k | $0.08 |
| review | quality/Q5-fix | fixer | 1 | 2 | 6 | 24.8k | 114.1k | 0.0k / 1.3k / 112.8k | $0.17 |
| review | quality/Q6-fix | fixer | 1 | 1 | 4 | 24.6k | 93.2k | 0.0k / 1.3k / 91.9k | $0.09 |
| review | quality/Q7-fix | fixer | 1 | 1 | 3 | 23.2k | 66.3k | 0.0k / 0.7k / 65.6k | $0.07 |
| review | quality/Q8-fix | fixer | 1 | 1 | 6 | 29.9k | 154.9k | 0.0k / 2.5k / 152.3k | $0.13 |
| review | quality/Q9-fix | fixer | 1 | 1 | 3 | 23.7k | 67.4k | 0.0k / 1.1k / 66.3k | $0.08 |
| review | quality/Q10-fix | fixer | 1 | 1 | 3 | 23.0k | 66.1k | 0.0k / 0.7k / 65.4k | $0.07 |
| review | quality/Q11-fix | fixer | 1 | 1 | 3 | 23.1k | 66.4k | 0.0k / 0.7k / 65.6k | $0.07 |
| review | quality/Q12-fix | fixer | 1 | 1 | 5 | 24.5k | 116.7k | 0.0k / 1.1k / 115.6k | $0.09 |
| review | quality/Q13-fix | fixer | 1 | 1 | 5 | 24.6k | 116.6k | 0.0k / 1.1k / 115.5k | $0.09 |
| review | quality/Q14-fix | fixer | 1 | 1 | 3 | 23.3k | 66.7k | 0.0k / 0.8k / 65.9k | $0.08 |
| review | quality/Q15-fix | fixer | 1 | 1 | 3 | 23.2k | 66.4k | 0.0k / 0.7k / 65.7k | $0.08 |
| review | quality/Q16-fix | fixer | 1 | 1 | 3 | 23.1k | 66.4k | 0.0k / 0.7k / 65.6k | $0.07 |
| review | quality/Q17-fix | fixer | 1 | 1 | 6 | 26.4k | 148.7k | 0.0k / 1.9k / 146.8k | $0.11 |
| review | quality/Q18-fix | fixer | 1 | 1 | 3 | 23.2k | 66.4k | 0.0k / 0.7k / 65.7k | $0.07 |
| review | quality/Q19-fix | fixer | 1 | 1 | 3 | 23.3k | 66.7k | 0.0k / 0.8k / 65.8k | $0.08 |
| review | quality/Q20-fix | fixer | 1 | 1 | 3 | 23.5k | 67.0k | 0.0k / 0.8k / 66.1k | $0.08 |
| review | quality/Q21-fix | fixer | 1 | 1 | 3 | 23.5k | 67.0k | 0.0k / 0.9k / 66.1k | $0.08 |
| review | quality/Q22-fix | fixer | 1 | 1 | 3 | 23.1k | 66.2k | 0.0k / 0.7k / 65.5k | $0.07 |
| review | quality/Q23-fix | fixer | 1 | 1 | 3 | 23.3k | 66.5k | 0.0k / 0.6k / 66.0k | $0.07 |
| review | quality/Q24-fix | fixer | 1 | 1 | 3 | 23.1k | 66.2k | 0.0k / 0.7k / 65.4k | $0.07 |
| review | quality/Q25-fix | fixer | 1 | 1 | 3 | 23.6k | 67.2k | 0.0k / 0.9k / 66.3k | $0.08 |
| review | quality/Q26-fix | fixer | 1 | 1 | 5 | 24.3k | 115.8k | 0.0k / 1.1k / 114.7k | $0.09 |
| review | quality/Q27-fix | fixer | 1 | 1 | 3 | 23.2k | 66.3k | 0.0k / 0.8k / 65.6k | $0.08 |
| review | quality/Q28-fix | fixer | 1 | 1 | 3 | 23.5k | 67.1k | 0.0k / 0.9k / 66.2k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 12.5k | 13.4k | 0.0k / 0.9k / 12.5k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 22.7k | 78.1k | 0.0k / 32.9k / 45.1k | $0.02 |

**Per role:** implementer 2.74M ($1.50) · spec-reviewer 741.0k ($0.84) · quality-reviewer 752.8k ($0.79) · skeptic 648.0k ($0.79) · fixer 2.26M ($2.39) · lesson-scribe 13.4k ($0.00) · scribe 78.1k ($0.02)

**Chain total:** 7.24M tokens · $6.34 (notional on the Max plan) · 55 agent runs ·
active 0h 37m · halted 0h 0m · slept on usage limits 2h 18m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 17-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 134182 | 27.8k | 0.3 |
| 17-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 164417 | 29.0k | 0.4 |
| 17-03/green | implementer | sonnet low | 1 | 1 | success | 17 | 453362 | 37.7k | 0.9 |
| 17-04/green | implementer | sonnet low | 1 | 1 | success | 24 | 342594 | 46.6k | 0.8 |
| 17-05/green | implementer | sonnet low | 1 | 1 | success | 29 | 460139 | 47.3k | 0.8 |
| 17-06/green | implementer | sonnet low | 1 | 1 | success | 15 | 447437 | 36.7k | 0.7 |
| 17-07/green | implementer | sonnet low | 1 | 1 | success | 23 | 742702 | 49.7k | 1.3 |
| review/spec/17-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 62033 | 22.4k | 0.1 |
| review/spec/17-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 61464 | 21.2k | 0.1 |
| review/spec/17-03 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 172688 | 47.0k | 0.2 |
| review/spec/17-04 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 73683 | 25.5k | 0.2 |
| review/spec/17-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 73082 | 26.7k | 0.2 |
| review/spec/17-06 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 181192 | 47.8k | 0.2 |
| review/spec/17-07 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 116837 | 31.2k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 151441 | 40.0k | 0.4 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 113443 | 38.0k | 0.5 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 284571 | 44.7k | 0.6 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 203361 | 45.7k | 0.5 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 141090 | 36.3k | 0.2 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 110252 | 38.6k | 0.2 |
| review/quality/B3-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 107597 | 37.1k | 0.3 |
| review/quality/B4-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 182174 | 38.1k | 0.3 |
| review/quality/B4-skeptic-2 | skeptic | sonnet medium | 0 | 1 | success | 6 | 106937 | 37.5k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66620 | 23.2k | 0.1 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 67023 | 23.4k | 0.2 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66682 | 23.3k | 0.1 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 5 | 68441 | 24.1k | 0.2 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 2 | 20126 | 20.0k | 0.0 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 7 | 93960 | 24.8k | 0.2 |
| review/quality/Q6-fix | fixer | sonnet low | 1 | 1 | success | 7 | 93224 | 24.6k | 0.2 |
| review/quality/Q7-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66336 | 23.2k | 0.1 |
| review/quality/Q8-fix | fixer | sonnet low | 1 | 1 | success | 13 | 154863 | 29.9k | 0.3 |
| review/quality/Q9-fix | fixer | sonnet low | 1 | 1 | success | 4 | 67368 | 23.7k | 0.2 |
| review/quality/Q10-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66064 | 23.0k | 0.1 |
| review/quality/Q11-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66355 | 23.1k | 0.1 |
| review/quality/Q12-fix | fixer | sonnet low | 1 | 1 | success | 7 | 116681 | 24.5k | 0.2 |
| review/quality/Q13-fix | fixer | sonnet low | 1 | 1 | success | 7 | 116620 | 24.6k | 0.2 |
| review/quality/Q14-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66743 | 23.3k | 0.2 |
| review/quality/Q15-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66434 | 23.2k | 0.1 |
| review/quality/Q16-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66355 | 23.1k | 0.1 |
| review/quality/Q17-fix | fixer | sonnet low | 1 | 1 | success | 9 | 148688 | 26.4k | 0.3 |
| review/quality/Q18-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66448 | 23.2k | 0.2 |
| review/quality/Q19-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66666 | 23.3k | 0.2 |
| review/quality/Q20-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66952 | 23.5k | 0.2 |
| review/quality/Q21-fix | fixer | sonnet low | 1 | 1 | success | 5 | 67041 | 23.5k | 0.2 |
| review/quality/Q22-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66182 | 23.1k | 0.1 |
| review/quality/Q23-fix | fixer | sonnet low | 1 | 1 | success | 4 | 66534 | 23.3k | 0.2 |
| review/quality/Q24-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66187 | 23.1k | 0.2 |
| review/quality/Q25-fix | fixer | sonnet low | 1 | 1 | success | 5 | 67216 | 23.6k | 0.3 |
| review/quality/Q26-fix | fixer | sonnet low | 1 | 1 | success | 7 | 115812 | 24.3k | 0.3 |
| review/quality/Q27-fix | fixer | sonnet low | 1 | 1 | success | 5 | 66320 | 23.2k | 0.2 |
| review/quality/Q28-fix | fixer | sonnet low | 1 | 1 | success | 5 | 67104 | 23.5k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 13436 | 12.5k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 38273 | 22.4k | 0.8 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 39792 | 22.7k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 1.1 | 0.4 |  |  |
| check | 7 | 0 | 1.4 | 0.4 |  |  |
| chain-gate | 2 | 0 | 8.4 | 6.1 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 28 | 0 | 1.3 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 28 | 0 | 28 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
