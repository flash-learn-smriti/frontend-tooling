---
tags: [chain-run]
topic: agentctl_repo
chain: "01"
finished: 2026-10-08
cost_usd: 4.85
tokens_m: 5.68
tokens: 5675552
tokens_input: 428
tokens_output: 87112
tokens_cache_read: 4634822
tokens_cache_write: 953190
agent_runs: 40
opus_cost_usd: 0.00
review_cost_usd: 2.13
gate_failures: 2
halts: 0
max_rung: 2
runs: 1
active_minutes: 347.4
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 241.9
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 2 | 18 | 45.9k | 611.3k | 0.0k / 0.7k / 610.6k | $0.08 |
| 01-01 | green | implementer | 1 | 1 | 4 | 27.1k | 95.2k | 0.0k / 1.2k / 94.0k | $0.13 |
| 01-02 | red | test-writer | 2 | 1 | 7 | 33.4k | 184.0k | 0.0k / 4.2k / 179.7k | $0.17 |
| 01-02 | green | implementer | 1 | 1 | 3 | 26.6k | 71.1k | 0.0k / 1.3k / 69.8k | $0.10 |
| 01-03 | red | test-writer | 2 | 1 | 8 | 38.2k | 242.1k | 0.0k / 4.9k / 237.2k | $0.21 |
| 01-03 | green | implementer | 1 | 1 | 4 | 28.4k | 99.7k | 0.0k / 1.1k / 98.5k | $0.11 |
| 01-04 | red | test-writer | 2 | 1 | 6 | 32.8k | 160.7k | 0.0k / 4.1k / 156.7k | $0.16 |
| 01-04 | green | implementer | 1 | 1 | 3 | 25.5k | 69.2k | 0.0k / 0.7k / 68.4k | $0.09 |
| 01-05 | red | test-writer | 2 | 1 | 8 | 36.0k | 225.7k | 0.0k / 5.1k / 220.5k | $0.20 |
| 01-05 | green | implementer | 1 | 2 | 8 | 30.5k | 203.5k | 0.0k / 3.0k / 200.5k | $0.22 |
| 01-05 | green/arbiter | arbiter | — | 1 | 6 | 22.0k | 126.0k | 0.0k / 2.9k / 123.1k | $0.14 |
| 01-05 | green/red-fix | test-writer | 2 | 1 | 4 | 26.7k | 100.6k | 0.0k / 1.6k / 99.0k | $0.11 |
| 01-06 | green | implementer | 1 | 1 | 6 | 38.2k | 180.2k | 0.0k / 4.3k / 175.9k | $0.19 |
| 01-07 | red | test-writer | 2 | 1 | 9 | 39.2k | 277.8k | 0.0k / 5.5k / 272.3k | $0.26 |
| 01-07 | green | implementer | 1 | 1 | 4 | 30.7k | 101.0k | 0.0k / 1.7k / 99.3k | $0.15 |
| 01-08 | green | implementer | 1 | 1 | 14 | 58.5k | 557.4k | 0.0k / 0.2k / 557.1k | $0.00 |
| 01-09 | green | implementer | 1 | 1 | 6 | 32.6k | 144.9k | 0.0k / 1.9k / 143.0k | $0.14 |
| 01-10 | green | implementer | 1 | 1 | 7 | 34.1k | 177.6k | 0.0k / 2.3k / 175.3k | $0.16 |
| review | spec/01-01 | spec-reviewer | — | 1 | 3 | 18.2k | 53.5k | 0.0k / 0.8k / 52.7k | $0.09 |
| review | spec/01-02 | spec-reviewer | — | 1 | 3 | 23.4k | 63.6k | 0.0k / 0.7k / 62.9k | $0.08 |
| review | spec/01-03 | spec-reviewer | — | 1 | 3 | 24.4k | 66.3k | 0.0k / 0.7k / 65.6k | $0.09 |
| review | spec/01-04 | spec-reviewer | — | 1 | 3 | 19.5k | 55.7k | 0.0k / 0.9k / 54.8k | $0.07 |
| review | spec/01-05 | spec-reviewer | — | 1 | 3 | 20.5k | 56.4k | 0.0k / 0.6k / 55.8k | $0.07 |
| review | spec/01-06 | spec-reviewer | — | 1 | 4 | 25.7k | 100.4k | 0.0k / 1.4k / 99.0k | $0.11 |
| review | spec/01-07 | spec-reviewer | — | 1 | 9 | 31.7k | 234.6k | 0.0k / 2.6k / 232.0k | $0.17 |
| review | spec/01-08 | spec-reviewer | — | 1 | 3 | 21.9k | 57.3k | 0.0k / 0.9k / 56.4k | $0.08 |
| review | spec/01-09 | spec-reviewer | — | 1 | 5 | 20.0k | 87.6k | 0.0k / 0.9k / 86.7k | $0.08 |
| review | spec/01-10 | spec-reviewer | — | 1 | 4 | 22.4k | 80.4k | 0.0k / 1.5k / 78.9k | $0.09 |
| review | quality/B1 | quality-reviewer | — | 1 | 5 | 43.0k | 186.7k | 0.0k / 3.4k / 183.2k | $0.22 |
| review | quality/B2 | quality-reviewer | — | 1 | 8 | 32.1k | 221.2k | 0.0k / 3.1k / 218.1k | $0.17 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 36.6k | 102.3k | 0.0k / 1.9k / 100.4k | $0.18 |
| review | quality/B2-skeptic | skeptic | — | 2 | 6 | 25.2k | 136.6k | 0.0k / 1.0k / 135.6k | $0.12 |
| review | quality/Q1-fix | fixer | 1 | 1 | 5 | 28.1k | 104.5k | 0.0k / 2.2k / 102.2k | $0.15 |
| review | quality/Q2-fix | fixer | 1 | 1 | 10 | 37.4k | 272.7k | 0.0k / 3.8k / 268.8k | $0.21 |
| review | quality/Q4-fix | fixer | 1 | 1 | 4 | 23.4k | 79.3k | 0.0k / 1.2k / 78.1k | $0.09 |
| review | quality/Q5-fix | fixer | 1 | 1 | 3 | 24.1k | 64.7k | 0.0k / 0.9k / 63.8k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 11.8k | 23.8k | 0.0k / 12.0k / 11.8k | $0.08 |

**Per role:** test-writer 1.80M ($1.20) · implementer 1.70M ($1.30) · arbiter 126.0k ($0.14) · spec-reviewer 855.8k ($0.91) · quality-reviewer 407.9k ($0.39) · skeptic 238.9k ($0.30) · fixer 521.2k ($0.53) · lesson-scribe 23.8k ($0.08)

**Chain total:** 5.68M tokens · $4.85 (notional on the Max plan) · 40 agent runs ·
active 5h 47m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | budget_exceeded | 15 | 536372 | 45.9k | 0.0 |
| 01-01/red | test-writer | sonnet medium | 2 | 2 | success | 4 | 74949 | 25.2k | 0.4 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 7 | 95182 | 27.1k | 0.8 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 184008 | 33.4k | 0.7 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 5 | 71081 | 26.6k | 0.5 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 242113 | 38.2k | 0.9 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 99655 | 28.4k | 0.5 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 160731 | 32.8k | 1.0 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 69168 | 25.5k | 0.3 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 225668 | 36.0k | 0.8 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 158259 | 30.5k | 1.6 |
| 01-05/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 8 | 126018 | 22.0k | 0.5 |
| 01-05/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 5 | 100614 | 26.7k | 1.1 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 3 | 45287 | 24.3k | 0.3 |
| 01-06/green | implementer | sonnet low | 1 | 1 | success | 13 | 180163 | 38.2k | 0.8 |
| 01-07/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 277806 | 39.2k | 1.3 |
| 01-07/green | implementer | sonnet low | 1 | 1 | success | 5 | 101035 | 30.7k | 0.4 |
| 01-08/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 14 | 557378 | 58.5k | 0.0 |
| 01-09/green | implementer | sonnet low | 1 | 1 | success | 11 | 144949 | 32.6k | 0.7 |
| 01-10/green | implementer | sonnet low | 1 | 1 | success | 11 | 177580 | 34.1k | 1.1 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 53537 | 18.2k | 0.1 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 63606 | 23.4k | 0.1 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 66338 | 24.4k | 0.1 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 55725 | 19.5k | 0.1 |
| review/spec/01-05 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 56367 | 20.5k | 0.1 |
| review/spec/01-06 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 100377 | 25.7k | 0.4 |
| review/spec/01-07 | spec-reviewer | sonnet high | 0 | 1 | success | 15 | 234594 | 31.7k | 0.5 |
| review/spec/01-08 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 57253 | 21.9k | 0.2 |
| review/spec/01-09 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 87599 | 20.0k | 0.2 |
| review/spec/01-10 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 80378 | 22.4k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 186688 | 43.0k | 0.5 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 12 | 221226 | 32.1k | 0.5 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 102347 | 36.6k | 0.4 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | timeout | 3 | 67383 | 24.4k | 0.0 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 69169 | 25.2k | 0.4 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 6 | 104455 | 28.1k | 0.7 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 15 | 272676 | 37.4k | 2.9 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 6 | 79309 | 23.4k | 0.3 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 5 | 64729 | 24.1k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 23780 | 11.8k | 1.7 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 8 | 1 | 0.1 | 0.0 |  |  |
| green | 10 | 0 | 1.6 | 0.7 |  |  |
| polish | 10 | 0 | 68.5 | 67.1 |  |  |
| check | 10 | 0 | 54.5 | 30.6 |  |  |
| t | 1 | 1 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 117.0 | 106.1 | 25 | 23 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 4 | 0 | 0.1 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 5 | 1 | 4 | 0 |

## Disputes

| Step | Ruling |
| --- | --- |
| 01-05 | test_wrong |

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 01-01 | red | 1 | tool/agentctl: tests do not compile |  |
| gate | 01-05/green/arbiter | t | 1 | 2 passed, 3 failed |  |
