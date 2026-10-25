---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "01"
finished: 2026-10-24
cost_usd: 3.96
tokens_m: 4.55
tokens: 4550912
tokens_input: 278
tokens_output: 88619
tokens_cache_read: 3718079
tokens_cache_write: 743936
agent_runs: 27
opus_cost_usd: 0.00
review_cost_usd: 1.56
gate_failures: 2
halts: 1
max_rung: 2
runs: 2
active_minutes: 28.6
halted_minutes: 41.1
slept_minutes: 0.0
gate_minutes: 13.2
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 5 | 36.8k | 166.1k | 0.0k / 3.8k / 162.2k | $0.20 |
| 01-01 | green | implementer | 1 | 1 | 5 | 33.0k | 158.1k | 0.0k / 1.5k / 156.6k | $0.16 |
| 01-02 | red | test-writer | 2 | 1 | 6 | 33.2k | 183.1k | 0.0k / 2.6k / 180.5k | $0.14 |
| 01-02 | green | implementer | 1 | 1 | 4 | 34.5k | 131.4k | 0.0k / 0.9k / 130.4k | $0.13 |
| 01-03 | red | test-writer | 2 | 1 | 10 | 38.4k | 321.9k | 0.0k / 5.3k / 316.6k | $0.20 |
| 01-03 | red | test-writer | 3 | 1 | 2 | 30.4k | 60.4k | 0.0k / 1.9k / 58.5k | $0.11 |
| 01-03 | green | implementer | 1 | 1 | 5 | 32.3k | 150.5k | 0.0k / 1.7k / 148.8k | $0.13 |
| 01-04 | red | test-writer | 2 | 1 | 7 | 48.3k | 281.5k | 0.0k / 7.6k / 273.9k | $0.26 |
| 01-04 | green | implementer | 1 | 1 | 8 | 49.1k | 348.5k | 0.0k / 6.3k / 342.2k | $0.26 |
| 01-05 | red | test-writer | 2 | 1 | 9 | 47.1k | 361.8k | 0.0k / 7.4k / 354.4k | $0.26 |
| 01-05 | green | implementer | 1 | 1 | 6 | 35.7k | 200.2k | 0.0k / 2.2k / 198.0k | $0.15 |
| 01-06 | red | test-writer | 2 | 1 | 9 | 43.1k | 350.7k | 0.0k / 4.8k / 345.9k | $0.22 |
| 01-06 | green | implementer | 1 | 1 | 5 | 41.6k | 194.6k | 0.0k / 2.6k / 192.0k | $0.18 |
| review | spec/01-01 | spec-reviewer | — | 1 | 4 | 23.9k | 87.2k | 0.0k / 1.2k / 86.0k | $0.11 |
| review | spec/01-02 | spec-reviewer | — | 1 | 2 | 22.3k | 40.8k | 0.0k / 0.5k / 40.3k | $0.07 |
| review | spec/01-03 | spec-reviewer | — | 1 | 5 | 31.0k | 135.6k | 0.0k / 1.7k / 133.9k | $0.13 |
| review | spec/01-04 | spec-reviewer | — | 1 | 4 | 34.8k | 122.8k | 0.0k / 2.0k / 120.8k | $0.14 |
| review | spec/01-05 | spec-reviewer | — | 1 | 6 | 29.5k | 153.9k | 0.0k / 1.8k / 152.0k | $0.12 |
| review | spec/01-06 | spec-reviewer | — | 1 | 4 | 31.9k | 111.9k | 0.0k / 1.4k / 110.5k | $0.12 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 47.3k | 303.9k | 0.0k / 6.3k / 297.6k | $0.26 |
| review | quality/B2 | quality-reviewer | — | 1 | 8 | 36.0k | 238.8k | 0.0k / 3.8k / 235.0k | $0.18 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 33.7k | 100.1k | 0.0k / 1.0k / 99.1k | $0.15 |
| review | quality/B2-skeptic | skeptic | — | 1 | 4 | 22.4k | 78.3k | 0.0k / 1.0k / 77.3k | $0.08 |
| review | quality/Q1-fix | fixer | 1 | 1 | 6 | 27.6k | 152.3k | 0.0k / 1.5k / 150.8k | $0.12 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 23.4k | 70.0k | 0.0k / 0.6k / 69.3k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.8k | 9.9k | 0.0k / 1.1k / 8.8k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 20.6k | 36.7k | 0.0k / 16.1k / 20.6k | $0.01 |

**Per role:** test-writer 1.73M ($1.39) · implementer 1.18M ($1.00) · spec-reviewer 652.2k ($0.70) · quality-reviewer 542.6k ($0.43) · skeptic 178.4k ($0.23) · fixer 222.3k ($0.19) · lesson-scribe 9.9k ($0.00) · scribe 36.7k ($0.01)

**Chain total:** 4.55M tokens · $3.96 (notional on the Max plan) · 27 agent runs ·
active 0h 28m · halted 0h 41m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 166080 | 36.8k | 0.5 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 7 | 158142 | 33.0k | 0.3 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 183109 | 33.2k | 0.4 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 6 | 131357 | 34.5k | 0.2 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 321879 | 38.4k | 0.7 |
| 01-03/red | test-writer | sonnet high | 3 | 2 | success | 3 | 60366 | 30.4k | 0.3 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 7 | 150487 | 32.3k | 0.3 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 281518 | 48.3k | 0.8 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 21 | 348489 | 49.1k | 0.8 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 361799 | 47.1k | 1.0 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 8 | 200176 | 35.7k | 0.4 |
| 01-06/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 350740 | 43.1k | 0.7 |
| 01-06/green | implementer | sonnet low | 1 | 1 | success | 10 | 194613 | 41.6k | 0.4 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 87200 | 23.9k | 0.2 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 40811 | 22.3k | 0.1 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 135618 | 31.0k | 0.2 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 122783 | 34.8k | 0.3 |
| review/spec/01-05 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 153884 | 29.5k | 0.3 |
| review/spec/01-06 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 111925 | 31.9k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 303855 | 47.3k | 0.8 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 238789 | 36.0k | 0.5 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 100103 | 33.7k | 0.1 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 78317 | 22.4k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 152312 | 27.6k | 0.3 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 4 | 69963 | 23.4k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9909 | 8.8k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 36688 | 20.6k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 8 | 2 | 0.0 | 0.0 |  |  |
| green | 6 | 0 | 0.2 | 0.1 |  |  |
| polish | 6 | 0 | 0.5 | 0.1 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 12.3 | 9.2 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 2 | 0 | 0.1 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 3 | 1 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 01-03 | red | 2 | tool/agentctl: tests do not compile |  |
| halt | 01-03/red |  | 1 | two agents in a row dispute the gate |  |
