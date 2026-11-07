---
tags: [chain-run]
topic: agentctl_legacy
chain: "14"
finished: 2026-11-07
cost_usd: 8.84
tokens_m: 10.05
tokens: 10054311
tokens_input: 682
tokens_output: 193204
tokens_cache_read: 8217531
tokens_cache_write: 1642894
agent_runs: 64
opus_cost_usd: 0.00
review_cost_usd: 6.84
gate_failures: 4
halts: 0
max_rung: 1
runs: 2
active_minutes: 0.0
halted_minutes: 1097.8
slept_minutes: 562.8
gate_minutes: 16.2
deferred_findings: 1
overrides: 0
---
# Chain 14 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 14-01 | green | implementer | 1 | 1 | 19 | 56.9k | 763.2k | 0.0k / 10.9k / 752.2k | $0.38 |
| 14-02 | green | implementer | 1 | 1 | 15 | 39.5k | 515.3k | 0.0k / 4.5k / 510.8k | $0.22 |
| 14-03 | green | implementer | 1 | 1 | 20 | 45.4k | 743.1k | 0.0k / 5.4k / 737.6k | $0.28 |
| 14-04 | green | implementer | 1 | 1 | 13 | 39.7k | 452.3k | 0.0k / 4.2k / 448.1k | $0.21 |
| 14-04 | check | fixer | 1 | 1 | 4 | 29.4k | 113.8k | 0.0k / 1.3k / 112.4k | $0.11 |
| 14-05 | green | implementer | 1 | 1 | 8 | 35.7k | 246.7k | 0.0k / 3.9k / 242.8k | $0.17 |
| 14-06 | green | implementer | 1 | 1 | 10 | 44.1k | 338.2k | 0.0k / 6.0k / 332.2k | $0.24 |
| 14-07 | green | implementer | 1 | 1 | 13 | 50.8k | 495.3k | 0.0k / 6.2k / 489.1k | $0.28 |
| chain-gate | agentctl | fixer | 1 | 1 | 5 | 25.5k | 118.7k | 0.0k / 1.3k / 117.4k | $0.09 |
| review | spec/14-01 | spec-reviewer | — | 1 | 3 | 29.6k | 82.4k | 0.0k / 1.2k / 81.2k | $0.11 |
| review | spec/14-02 | spec-reviewer | — | 1 | 8 | 40.8k | 229.2k | 0.0k / 4.5k / 224.7k | $0.20 |
| review | spec/14-03 | spec-reviewer | — | 1 | 12 | 46.0k | 413.3k | 0.0k / 4.9k / 408.4k | $0.24 |
| review | spec/14-04 | spec-reviewer | — | 1 | 4 | 50.7k | 190.4k | 0.0k / 2.3k / 188.1k | $0.21 |
| review | spec/14-05 | spec-reviewer | — | 1 | 2 | 23.0k | 45.7k | 0.0k / 0.8k / 45.0k | $0.08 |
| review | spec/14-06 | spec-reviewer | — | 1 | 4 | 23.7k | 92.9k | 0.0k / 1.9k / 91.0k | $0.09 |
| review | spec/14-07 | spec-reviewer | — | 1 | 3 | 26.8k | 78.3k | 0.0k / 1.5k / 76.8k | $0.10 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 45.5k | 123.0k | 0.0k / 4.6k / 118.4k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 6 | 47.8k | 235.9k | 0.0k / 7.0k / 228.8k | $0.25 |
| review | quality/B3 | quality-reviewer | — | 1 | 4 | 37.2k | 146.8k | 0.0k / 4.3k / 142.5k | $0.18 |
| review | quality/B4 | quality-reviewer | — | 1 | 1 | 34.6k | 39.4k | 0.0k / 4.7k / 34.6k | $0.16 |
| review | quality/B5 | quality-reviewer | — | 1 | 3 | 46.1k | 123.2k | 0.0k / 4.7k / 118.5k | $0.21 |
| review | quality/B6 | quality-reviewer | — | 1 | 4 | 43.9k | 158.2k | 0.0k / 2.9k / 155.3k | $0.19 |
| review | quality/B7 | quality-reviewer | — | 1 | 4 | 39.8k | 152.1k | 0.0k / 3.3k / 148.8k | $0.18 |
| review | quality/B8 | quality-reviewer | — | 2 | 5 | 33.0k | 126.8k | 0.0k / 3.3k / 123.5k | $0.26 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 38.2k | 146.3k | 0.0k / 1.7k / 144.7k | $0.18 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 37.7k | 108.3k | 0.0k / 1.8k / 106.5k | $0.15 |
| review | quality/B3-skeptic | skeptic | — | 1 | 4 | 36.9k | 140.6k | 0.0k / 2.3k / 138.3k | $0.16 |
| review | quality/B4-skeptic | skeptic | — | 1 | 3 | 37.3k | 107.6k | 0.0k / 1.9k / 105.7k | $0.15 |
| review | quality/B5-skeptic | skeptic | — | 1 | 3 | 37.5k | 107.5k | 0.0k / 1.9k / 105.5k | $0.15 |
| review | quality/B6-skeptic | skeptic | — | 1 | 3 | 35.6k | 100.6k | 0.0k / 1.5k / 99.0k | $0.14 |
| review | quality/B7-skeptic | skeptic | — | 1 | 3 | 36.9k | 106.9k | 0.0k / 1.7k / 105.2k | $0.15 |
| review | quality/B8-skeptic | skeptic | — | 1 | 3 | 31.3k | 89.2k | 0.0k / 1.6k / 87.6k | $0.12 |
| review | quality/Q1-fix | fixer | 1 | 1 | 7 | 34.5k | 207.4k | 0.0k / 3.5k / 203.9k | $0.19 |
| review | quality/Q2-fix | fixer | 1 | 1 | 4 | 28.2k | 105.4k | 0.0k / 1.2k / 104.1k | $0.10 |
| review | quality/Q3-fix | fixer | 1 | 1 | 6 | 25.3k | 142.4k | 0.0k / 1.3k / 141.1k | $0.10 |
| review | quality/Q4-fix | fixer | 1 | 1 | 3 | 25.4k | 69.5k | 0.0k / 0.8k / 68.7k | $0.08 |
| review | quality/Q5-fix | fixer | 1 | 1 | 4 | 23.4k | 89.5k | 0.0k / 0.8k / 88.7k | $0.08 |
| review | quality/Q6-fix | fixer | 1 | 1 | 4 | 25.9k | 94.7k | 0.0k / 0.9k / 93.7k | $0.09 |
| review | quality/Q7-fix | fixer | 1 | 1 | 5 | 26.2k | 115.8k | 0.0k / 1.3k / 114.5k | $0.10 |
| review | quality/Q8-fix | fixer | 1 | 1 | 5 | 24.2k | 113.4k | 0.0k / 1.0k / 112.4k | $0.09 |
| review | quality/Q9-fix | fixer | 1 | 1 | 4 | 28.9k | 101.2k | 0.0k / 1.1k / 100.1k | $0.10 |
| review | quality/Q10-fix | fixer | 1 | 1 | 5 | 30.8k | 132.6k | 0.0k / 3.6k / 128.9k | $0.14 |
| review | quality/Q11-fix | fixer | 1 | 1 | 3 | 23.8k | 68.8k | 0.0k / 0.6k / 68.2k | $0.08 |
| review | quality/Q12-fix | fixer | 1 | 1 | 3 | 24.2k | 69.5k | 0.0k / 0.9k / 68.6k | $0.08 |
| review | quality/Q13-fix | fixer | 1 | 1 | 3 | 23.9k | 68.8k | 0.0k / 0.7k / 68.1k | $0.08 |
| review | quality/Q14-fix | fixer | 1 | 1 | 3 | 23.7k | 68.5k | 0.0k / 0.6k / 67.9k | $0.08 |
| review | quality/Q15-fix | fixer | 1 | 1 | 4 | 24.4k | 93.4k | 0.0k / 1.6k / 91.8k | $0.09 |
| review | quality/Q16-fix | fixer | 1 | 1 | 3 | 23.8k | 68.8k | 0.0k / 0.6k / 68.2k | $0.08 |
| review | quality/Q17-fix | fixer | 1 | 1 | 6 | 33.5k | 169.6k | 0.0k / 5.0k / 164.6k | $0.17 |
| review | quality/Q18-fix | fixer | 1 | 1 | 3 | 23.9k | 68.9k | 0.0k / 0.6k / 68.2k | $0.08 |
| review | quality/Q19-fix | fixer | 1 | 1 | 4 | 22.7k | 89.0k | 0.0k / 0.8k / 88.2k | $0.08 |
| review | quality/Q20-fix | fixer | 1 | 1 | 3 | 23.6k | 68.2k | 0.0k / 0.5k / 67.7k | $0.08 |
| review | quality/Q21-fix | fixer | 1 | 1 | 2 | 22.2k | 44.7k | 0.0k / 1.2k / 43.5k | $0.07 |
| review | quality/Q22-fix | fixer | 1 | 1 | 3 | 24.1k | 69.2k | 0.0k / 0.7k / 68.5k | $0.08 |
| review | quality/Q23-fix | fixer | 1 | 1 | 12 | 72.8k | 579.4k | 0.0k / 19.9k / 559.4k | $0.51 |
| review | quality/Q24-fix | fixer | 1 | 1 | 4 | 22.9k | 89.5k | 0.0k / 0.8k / 88.7k | $0.08 |
| review | quality/Q25-fix | fixer | 1 | 1 | 4 | 22.1k | 87.3k | 0.0k / 1.0k / 86.4k | $0.08 |
| review | quality/Q25-fix | fixer | 2 | 1 | 1 | 22.3k | 22.9k | 0.0k / 0.6k / 22.3k | $0.07 |
| review | quality/Q26-fix | fixer | 1 | 1 | 3 | 23.9k | 69.1k | 0.0k / 0.6k / 68.4k | $0.08 |
| review | quality/Q27-fix | fixer | 1 | 1 | 3 | 24.1k | 69.5k | 0.0k / 0.6k / 68.8k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 16.9k | 19.3k | 0.0k / 2.3k / 16.9k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 22.6k | 67.1k | 0.0k / 27.9k / 39.1k | $0.02 |

**Per role:** implementer 3.55M ($1.77) · fixer 3.27M ($3.18) · spec-reviewer 1.13M ($1.03) · quality-reviewer 1.11M ($1.63) · skeptic 907.0k ($1.19) · lesson-scribe 19.3k ($0.00) · scribe 67.1k ($0.02)

**Chain total:** 10.05M tokens · $8.84 (notional on the Max plan) · 64 agent runs ·
active 0h 0m · halted 18h 17m · slept on usage limits 9h 22m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 14-01/green | implementer | sonnet low | 1 | 1 | success | 46 | 763161 | 56.9k | 1.9 |
| 14-02/green | implementer | sonnet low | 1 | 1 | success | 16 | 515330 | 39.5k | 1.4 |
| 14-03/green | implementer | sonnet low | 1 | 1 | success | 25 | 743125 | 45.4k | 1.9 |
| 14-04/green | implementer | sonnet low | 1 | 1 | success | 14 | 452286 | 39.7k | 0.9 |
| 14-04/check | fixer | sonnet low | 1 | 1 | success | 5 | 113779 | 29.4k | 1.0 |
| 14-05/green | implementer | sonnet low | 1 | 1 | success | 20 | 246655 | 35.7k | 0.6 |
| 14-06/green | implementer | sonnet low | 1 | 1 | success | 23 | 338174 | 44.1k | 0.9 |
| 14-07/green | implementer | sonnet low | 1 | 1 | success | 24 | 495302 | 50.8k | 1.1 |
| chain-gate/agentctl | fixer | sonnet low | 1 | 1 | success | 8 | 118672 | 25.5k | 0.3 |
| review/spec/14-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 82362 | 29.6k | 0.2 |
| review/spec/14-02 | spec-reviewer | sonnet high | 0 | 1 | success | 18 | 229169 | 40.8k | 0.7 |
| review/spec/14-03 | spec-reviewer | sonnet high | 0 | 1 | success | 21 | 413329 | 46.0k | 0.8 |
| review/spec/14-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 190355 | 50.7k | 0.3 |
| review/spec/14-05 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 45731 | 23.0k | 0.1 |
| review/spec/14-06 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 92893 | 23.7k | 0.4 |
| review/spec/14-07 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 78267 | 26.8k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 123029 | 45.5k | 0.5 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 235887 | 47.8k | 1.1 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 146830 | 37.2k | 0.6 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 39369 | 34.6k | 0.5 |
| review/quality/B5 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 123194 | 46.1k | 0.6 |
| review/quality/B6 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 158229 | 43.9k | 0.4 |
| review/quality/B7 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 152102 | 39.8k | 0.4 |
| review/quality/B8 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 30861 | 29.7k | 0.1 |
| review/quality/B8 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 95931 | 33.0k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 146339 | 38.2k | 0.2 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 108327 | 37.7k | 0.3 |
| review/quality/B3-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 140606 | 36.9k | 0.3 |
| review/quality/B4-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 107631 | 37.3k | 0.3 |
| review/quality/B5-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 107497 | 37.5k | 0.2 |
| review/quality/B6-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 100558 | 35.6k | 0.2 |
| review/quality/B7-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 106913 | 36.9k | 0.2 |
| review/quality/B8-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 89160 | 31.3k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 207397 | 34.5k | 0.6 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 105375 | 28.2k | 0.2 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 7 | 142429 | 25.3k | 0.3 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 5 | 69538 | 25.4k | 0.2 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 5 | 89529 | 23.4k | 0.2 |
| review/quality/Q6-fix | fixer | sonnet low | 1 | 1 | success | 5 | 94696 | 25.9k | 0.2 |
| review/quality/Q7-fix | fixer | sonnet low | 1 | 1 | success | 6 | 115779 | 26.2k | 0.3 |
| review/quality/Q8-fix | fixer | sonnet low | 1 | 1 | success | 6 | 113394 | 24.2k | 0.2 |
| review/quality/Q9-fix | fixer | sonnet low | 1 | 1 | success | 5 | 101168 | 28.9k | 0.2 |
| review/quality/Q10-fix | fixer | sonnet low | 1 | 1 | success | 13 | 132579 | 30.8k | 0.4 |
| review/quality/Q11-fix | fixer | sonnet low | 1 | 1 | success | 4 | 68841 | 23.8k | 0.1 |
| review/quality/Q12-fix | fixer | sonnet low | 1 | 1 | success | 5 | 69490 | 24.2k | 0.2 |
| review/quality/Q13-fix | fixer | sonnet low | 1 | 1 | success | 5 | 68810 | 23.9k | 0.2 |
| review/quality/Q14-fix | fixer | sonnet low | 1 | 1 | success | 4 | 68515 | 23.7k | 0.1 |
| review/quality/Q15-fix | fixer | sonnet low | 1 | 1 | success | 5 | 93358 | 24.4k | 0.3 |
| review/quality/Q16-fix | fixer | sonnet low | 1 | 1 | success | 4 | 68823 | 23.8k | 0.1 |
| review/quality/Q17-fix | fixer | sonnet low | 1 | 1 | success | 19 | 169580 | 33.5k | 0.6 |
| review/quality/Q18-fix | fixer | sonnet low | 1 | 1 | success | 4 | 68862 | 23.9k | 0.2 |
| review/quality/Q19-fix | fixer | sonnet low | 1 | 1 | success | 5 | 88988 | 22.7k | 0.2 |
| review/quality/Q20-fix | fixer | sonnet low | 1 | 1 | success | 4 | 68239 | 23.6k | 0.1 |
| review/quality/Q21-fix | fixer | sonnet low | 1 | 1 | success | 3 | 44703 | 22.2k | 0.2 |
| review/quality/Q22-fix | fixer | sonnet low | 1 | 1 | success | 5 | 69169 | 24.1k | 0.2 |
| review/quality/Q23-fix | fixer | sonnet low | 1 | 1 | success | 59 | 579377 | 72.8k | 2.1 |
| review/quality/Q24-fix | fixer | sonnet low | 1 | 1 | success | 5 | 89536 | 22.9k | 0.3 |
| review/quality/Q25-fix | fixer | sonnet low | 1 | 1 | success | 5 | 87323 | 22.1k | 0.3 |
| review/quality/Q25-fix | fixer | sonnet medium | 2 | 2 | success | 2 | 22872 | 22.3k | 0.1 |
| review/quality/Q26-fix | fixer | sonnet low | 1 | 1 | success | 4 | 69065 | 23.9k | 0.1 |
| review/quality/Q27-fix | fixer | sonnet low | 1 | 1 | success | 4 | 69470 | 24.1k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 19258 | 16.9k | 0.2 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 26961 | 16.6k | 0.5 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 40134 | 22.6k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.4 | 0.1 |  |  |
| polish | 7 | 0 | 1.4 | 0.4 |  |  |
| check | 8 | 1 | 3.0 | 0.6 |  |  |
| chain-gate | 3 | 1 | 10.4 | 6.0 | 28 | 50 |
| quick | 29 | 2 | 0.8 | 0.3 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 27 | 0 | 26 | 1 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 14-04 | check | 1 | 1 forbid pattern(s) matched |  |
| gate | chain | chain-gate | 1 | failed: test |  |
| gate | review/quality/Q25-fix | quick | 2 | tests removed or weakened |  |
