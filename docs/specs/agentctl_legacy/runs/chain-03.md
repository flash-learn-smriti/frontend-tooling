---
tags: [chain-run]
topic: agentctl_legacy
chain: "03"
finished: 2026-11-05
cost_usd: 2.44
tokens_m: 2.73
tokens: 2729135
tokens_input: 220
tokens_output: 55962
tokens_cache_read: 2195498
tokens_cache_write: 477455
agent_runs: 23
opus_cost_usd: 0.00
review_cost_usd: 1.37
gate_failures: 2
halts: 0
max_rung: 1
runs: 1
active_minutes: 24.1
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 9.9
deferred_findings: 1
overrides: 0
---
# Chain 03 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 03-01 | green | implementer | 1 | 1 | 12 | 41.5k | 432.3k | 0.0k / 5.5k / 426.8k | $0.26 |
| 03-02 | green | implementer | 1 | 1 | 5 | 34.3k | 155.0k | 0.0k / 2.3k / 152.7k | $0.14 |
| 03-03 | green | implementer | 1 | 1 | 5 | 31.9k | 150.8k | 0.0k / 2.1k / 148.7k | $0.13 |
| 03-04 | green | implementer | 1 | 1 | 6 | 28.7k | 163.8k | 0.0k / 1.7k / 162.0k | $0.12 |
| 03-05 | green | implementer | 1 | 1 | 6 | 32.0k | 174.2k | 0.0k / 2.2k / 172.0k | $0.13 |
| 03-06 | green | implementer | 1 | 1 | 8 | 36.3k | 248.8k | 0.0k / 3.4k / 245.4k | $0.17 |
| 03-07 | green | implementer | 1 | 1 | 5 | 27.3k | 131.1k | 0.0k / 1.4k / 129.7k | $0.10 |
| review | spec/03-01 | spec-reviewer | — | 1 | 3 | 22.5k | 65.8k | 0.0k / 1.2k / 64.6k | $0.09 |
| review | spec/03-02 | spec-reviewer | — | 1 | 2 | 19.7k | 39.5k | 0.0k / 0.5k / 39.1k | $0.06 |
| review | spec/03-03 | spec-reviewer | — | 1 | 3 | 25.3k | 66.5k | 0.0k / 1.2k / 65.3k | $0.09 |
| review | spec/03-04 | spec-reviewer | — | 1 | 5 | 25.9k | 112.2k | 0.0k / 2.5k / 109.7k | $0.11 |
| review | spec/03-05 | spec-reviewer | — | 1 | 3 | 22.9k | 67.7k | 0.0k / 1.3k / 66.4k | $0.08 |
| review | spec/03-06 | spec-reviewer | — | 1 | 4 | 24.2k | 87.8k | 0.0k / 1.5k / 86.3k | $0.09 |
| review | spec/03-07 | spec-reviewer | — | 1 | 6 | 27.6k | 136.5k | 0.0k / 2.0k / 134.6k | $0.11 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 38.3k | 108.4k | 0.0k / 4.3k / 104.1k | $0.18 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 34.2k | 128.2k | 0.0k / 1.9k / 126.3k | $0.14 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 25.5k | 72.8k | 0.0k / 0.7k / 72.1k | $0.08 |
| review | quality/Q2-fix | fixer | 1 | 1 | 4 | 25.9k | 99.0k | 0.0k / 1.1k / 97.9k | $0.09 |
| review | quality/Q3-fix | fixer | 1 | 1 | 5 | 26.2k | 124.6k | 0.0k / 1.1k / 123.4k | $0.10 |
| review | quality/Q4-fix | fixer | 1 | 1 | 3 | 23.1k | 68.3k | 0.0k / 0.9k / 67.4k | $0.08 |
| review | quality/Q4-fix | fixer | 2 | 1 | 2 | 24.1k | 48.5k | 0.0k / 0.7k / 47.8k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.3k | 10.3k | 0.0k / 1.0k / 9.3k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 21.4k | 37.0k | 0.0k / 15.6k / 21.4k | $0.01 |

**Per role:** implementer 1.46M ($1.05) · spec-reviewer 576.0k ($0.63) · quality-reviewer 108.4k ($0.18) · skeptic 128.2k ($0.14) · fixer 413.2k ($0.43) · lesson-scribe 10.3k ($0.00) · scribe 37.0k ($0.01)

**Chain total:** 2.73M tokens · $2.44 (notional on the Max plan) · 23 agent runs ·
active 0h 24m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 03-01/green | implementer | sonnet low | 1 | 1 | success | 20 | 432339 | 41.5k | 1.0 |
| 03-02/green | implementer | sonnet low | 1 | 1 | success | 11 | 155045 | 34.3k | 0.5 |
| 03-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 150757 | 31.9k | 0.4 |
| 03-04/green | implementer | sonnet low | 1 | 1 | success | 7 | 163763 | 28.7k | 0.5 |
| 03-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 174220 | 32.0k | 0.8 |
| 03-06/green | implementer | sonnet low | 1 | 1 | success | 19 | 248800 | 36.3k | 0.7 |
| 03-07/green | implementer | sonnet low | 1 | 1 | success | 6 | 131077 | 27.3k | 0.4 |
| review/spec/03-01 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 65763 | 22.5k | 0.3 |
| review/spec/03-02 | spec-reviewer | sonnet high | 0 | 1 | success | 3 | 39542 | 19.7k | 0.1 |
| review/spec/03-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 66507 | 25.3k | 0.3 |
| review/spec/03-04 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 112216 | 25.9k | 0.5 |
| review/spec/03-05 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 67703 | 22.9k | 0.3 |
| review/spec/03-06 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 87760 | 24.2k | 0.3 |
| review/spec/03-07 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 136526 | 27.6k | 0.4 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 108383 | 38.3k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 128233 | 34.2k | 0.4 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 72848 | 25.5k | 0.2 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 7 | 98973 | 25.9k | 0.3 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 7 | 124579 | 26.2k | 0.3 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 4 | 68280 | 23.1k | 0.3 |
| review/quality/Q4-fix | fixer | sonnet medium | 2 | 2 | success | 3 | 48506 | 24.1k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10308 | 9.3k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 37007 | 21.4k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.3 | 0.1 |  |  |
| polish | 7 | 0 | 0.6 | 0.1 |  |  |
| check | 7 | 0 | 0.6 | 0.3 |  |  |
| chain-gate | 2 | 0 | 8.2 | 5.9 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 5 | 2 | 0.2 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 4 | 0 | 3 | 1 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | review/quality/Q4-fix | quick | 2 | tests removed or weakened |  |
