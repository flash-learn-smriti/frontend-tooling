---
tags: [chain-run]
topic: agentctl_commands
chain: "06"
finished: 2026-10-21
cost_usd: 3.18
tokens_m: 4.09
tokens: 4092221
tokens_input: 254
tokens_output: 79614
tokens_cache_read: 3437035
tokens_cache_write: 575318
agent_runs: 22
opus_cost_usd: 0.00
review_cost_usd: 1.46
gate_failures: 1
halts: 0
max_rung: 1
runs: 1
active_minutes: 31.6
halted_minutes: 0.0
slept_minutes: 130.8
gate_minutes: 13.6
deferred_findings: 0
overrides: 0
---
# Chain 06 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 06-01 | green | implementer | 1 | 1 | 14 | 41.4k | 489.0k | 0.0k / 4.5k / 484.5k | $0.23 |
| 06-02 | green | implementer | 1 | 1 | 14 | 47.0k | 552.5k | 0.0k / 8.5k / 544.0k | $0.29 |
| 06-03 | green | implementer | 1 | 2 | 17 | 41.7k | 539.3k | 0.0k / 8.3k / 530.9k | $0.38 |
| 06-04 | green | implementer | 1 | 1 | 11 | 45.6k | 400.8k | 0.0k / 10.1k / 390.7k | $0.29 |
| 06-05 | green | implementer | 1 | 1 | 7 | 38.6k | 234.3k | 0.0k / 5.3k / 229.0k | $0.20 |
| 06-06 | green | implementer | 1 | 1 | 6 | 40.7k | 208.0k | 0.0k / 6.3k / 201.7k | $0.21 |
| chain-gate | agentctl | fixer | 1 | 1 | 3 | 23.5k | 68.5k | 0.0k / 0.7k / 67.7k | $0.11 |
| review | spec/06-01 | spec-reviewer | — | 1 | 4 | 25.9k | 94.6k | 0.0k / 1.3k / 93.2k | $0.12 |
| review | spec/06-02 | spec-reviewer | — | 1 | 4 | 27.8k | 104.4k | 0.0k / 1.7k / 102.7k | $0.11 |
| review | spec/06-03 | spec-reviewer | — | 1 | 5 | 23.4k | 113.8k | 0.0k / 1.6k / 112.1k | $0.09 |
| review | spec/06-04 | spec-reviewer | — | 1 | 3 | 25.1k | 73.7k | 0.0k / 1.4k / 72.3k | $0.09 |
| review | spec/06-05 | spec-reviewer | — | 1 | 4 | 24.1k | 92.6k | 0.0k / 1.1k / 91.4k | $0.09 |
| review | spec/06-06 | spec-reviewer | — | 1 | 3 | 19.3k | 57.1k | 0.0k / 1.3k / 55.7k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 8 | 43.9k | 298.0k | 0.0k / 5.1k / 292.9k | $0.23 |
| review | quality/B2 | quality-reviewer | — | 1 | 7 | 43.9k | 264.3k | 0.0k / 3.2k / 261.1k | $0.20 |
| review | quality/B1-skeptic | skeptic | — | 1 | 2 | 31.6k | 62.5k | 0.0k / 0.5k / 62.1k | $0.13 |
| review | quality/B2-skeptic | skeptic | — | 1 | 6 | 34.5k | 202.4k | 0.0k / 1.0k / 201.3k | $0.14 |
| review | quality/Q1-fix | fixer | 1 | 1 | 5 | 25.3k | 120.3k | 0.0k / 1.4k / 118.9k | $0.10 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 24.8k | 71.4k | 0.0k / 0.7k / 70.7k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.0k | 9.8k | 0.0k / 0.8k / 9.0k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 20.3k | 35.0k | 0.0k / 14.7k / 20.3k | $0.01 |

**Per role:** implementer 2.42M ($1.60) · fixer 260.2k ($0.28) · spec-reviewer 536.1k ($0.57) · quality-reviewer 562.3k ($0.44) · skeptic 264.9k ($0.27) · lesson-scribe 9.8k ($0.00) · scribe 35.0k ($0.01)

**Chain total:** 4.09M tokens · $3.18 (notional on the Max plan) · 22 agent runs ·
active 0h 31m · halted 0h 0m · slept on usage limits 2h 10m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 06-01/green | implementer | sonnet low | 1 | 1 | success | 16 | 488993 | 41.4k | 3.5 |
| 06-02/green | implementer | sonnet low | 1 | 1 | success | 18 | 552531 | 47.0k | 1.1 |
| 06-03/green | implementer | sonnet low | 1 | 1 | success | 5 | 82918 | 29.5k | 0.1 |
| 06-03/green | implementer | sonnet low | 1 | 1 | success | 18 | 456352 | 41.7k | 1.1 |
| 06-04/green | implementer | sonnet low | 1 | 1 | success | 21 | 400784 | 45.6k | 1.3 |
| 06-05/green | implementer | sonnet low | 1 | 1 | success | 11 | 234328 | 38.6k | 0.8 |
| 06-06/green | implementer | sonnet low | 1 | 1 | success | 14 | 208006 | 40.7k | 0.8 |
| chain-gate/agentctl | fixer | sonnet low | 1 | 1 | success | 4 | 68469 | 23.5k | 0.2 |
| review/spec/06-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 94569 | 25.9k | 0.4 |
| review/spec/06-02 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 104420 | 27.8k | 0.3 |
| review/spec/06-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 113772 | 23.4k | 0.3 |
| review/spec/06-04 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 73664 | 25.1k | 0.3 |
| review/spec/06-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 92571 | 24.1k | 0.3 |
| review/spec/06-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 57067 | 19.3k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 297997 | 43.9k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 264334 | 43.9k | 0.7 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 62547 | 31.6k | 0.2 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 202378 | 34.5k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 7 | 120339 | 25.3k | 0.4 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 71371 | 24.8k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9831 | 9.0k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 34980 | 20.3k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 6 | 0 | 0.5 | 0.1 |  |  |
| polish | 6 | 0 | 0.5 | 0.1 |  |  |
| check | 6 | 0 | 0.3 | 0.1 |  |  |
| chain-gate | 3 | 1 | 12.1 | 6.3 | 27 | 48 |
| quick | 3 | 0 | 0.1 | 0.1 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 2 | 0 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | chain | chain-gate | 1 | failed: test |  |
