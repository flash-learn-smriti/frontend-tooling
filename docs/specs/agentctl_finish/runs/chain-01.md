---
tags: [chain-run]
topic: agentctl_finish
chain: "01"
finished: 2026-11-09
cost_usd: 5.78
tokens_m: 6.27
tokens: 6265751
tokens_input: 436
tokens_output: 147574
tokens_cache_read: 5032357
tokens_cache_write: 1085384
agent_runs: 40
opus_cost_usd: 0.00
review_cost_usd: 1.84
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 42.6
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 12.8
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 7 | 39.1k | 239.6k | 0.0k / 4.5k / 235.1k | $0.22 |
| 01-01 | green | implementer | 1 | 1 | 5 | 35.1k | 156.9k | 0.0k / 2.7k / 154.2k | $0.18 |
| 01-02 | red | test-writer | 2 | 1 | 4 | 36.3k | 132.0k | 0.0k / 4.6k / 127.4k | $0.17 |
| 01-02 | green | implementer | 1 | 1 | 3 | 32.0k | 91.0k | 0.0k / 1.7k / 89.3k | $0.12 |
| 01-03 | red | test-writer | 2 | 1 | 6 | 39.0k | 205.3k | 0.0k / 5.2k / 200.1k | $0.19 |
| 01-03 | green | implementer | 1 | 1 | 5 | 34.7k | 157.1k | 0.0k / 3.5k / 153.6k | $0.16 |
| 01-04 | red | test-writer | 2 | 1 | 11 | 42.7k | 399.9k | 0.0k / 6.6k / 393.3k | $0.24 |
| 01-04 | green | implementer | 1 | 2 | 6 | 30.8k | 177.1k | 0.0k / 2.1k / 175.0k | $0.21 |
| 01-04 | green/arbiter | arbiter | — | 1 | 2 | 24.6k | 46.1k | 0.0k / 1.3k / 44.9k | $0.11 |
| 01-04 | green/red-fix | test-writer | 2 | 1 | 4 | 35.4k | 132.8k | 0.0k / 1.5k / 131.3k | $0.13 |
| 01-05 | red | test-writer | 2 | 1 | 8 | 40.3k | 285.0k | 0.0k / 5.2k / 279.8k | $0.20 |
| 01-05 | green | implementer | 1 | 1 | 3 | 32.4k | 91.7k | 0.0k / 1.8k / 89.9k | $0.12 |
| 01-06 | red | test-writer | 2 | 1 | 5 | 40.2k | 186.7k | 0.0k / 6.1k / 180.6k | $0.20 |
| 01-06 | green | implementer | 1 | 1 | 5 | 32.5k | 155.5k | 0.0k / 2.0k / 153.4k | $0.13 |
| 01-07 | red | test-writer | 2 | 1 | 10 | 54.7k | 445.6k | 0.0k / 9.7k / 435.8k | $0.32 |
| 01-07 | green | implementer | 1 | 1 | 7 | 43.4k | 274.2k | 0.0k / 4.5k / 269.7k | $0.21 |
| 01-08 | red | test-writer | 2 | 1 | 11 | 50.7k | 464.3k | 0.0k / 8.6k / 455.7k | $0.30 |
| 01-08 | green | implementer | 1 | 1 | 4 | 35.6k | 133.8k | 0.0k / 1.8k / 132.0k | $0.14 |
| 01-09 | red | test-writer | 2 | 1 | 11 | 42.8k | 410.0k | 0.0k / 5.4k / 404.6k | $0.23 |
| 01-09 | green | implementer | 1 | 1 | 4 | 32.0k | 121.4k | 0.0k / 1.6k / 119.8k | $0.12 |
| 01-10 | red | test-writer | 2 | 1 | 2 | 29.7k | 59.4k | 0.0k / 0.7k / 58.6k | $0.10 |
| 01-10 | green | implementer | 1 | 1 | 3 | 29.9k | 85.9k | 0.0k / 0.9k / 85.0k | $0.10 |
| review | spec/01-01 | spec-reviewer | — | 1 | 4 | 25.4k | 95.7k | 0.0k / 2.5k / 93.3k | $0.13 |
| review | spec/01-02 | spec-reviewer | — | 1 | 5 | 26.8k | 119.9k | 0.0k / 2.2k / 117.7k | $0.11 |
| review | spec/01-03 | spec-reviewer | — | 1 | 5 | 28.9k | 129.7k | 0.0k / 1.6k / 128.2k | $0.11 |
| review | spec/01-04 | spec-reviewer | — | 1 | 4 | 29.8k | 104.3k | 0.0k / 1.1k / 103.2k | $0.11 |
| review | spec/01-05 | spec-reviewer | — | 1 | 4 | 28.0k | 101.6k | 0.0k / 1.4k / 100.2k | $0.11 |
| review | spec/01-06 | spec-reviewer | — | 1 | 3 | 26.4k | 72.2k | 0.0k / 2.0k / 70.2k | $0.10 |
| review | spec/01-07 | spec-reviewer | — | 1 | 6 | 37.4k | 191.8k | 0.0k / 4.3k / 187.5k | $0.18 |
| review | spec/01-08 | spec-reviewer | — | 1 | 5 | 29.6k | 127.0k | 0.0k / 1.3k / 125.7k | $0.11 |
| review | spec/01-09 | spec-reviewer | — | 1 | 4 | 26.7k | 94.8k | 0.0k / 1.3k / 93.5k | $0.10 |
| review | spec/01-10 | spec-reviewer | — | 1 | 4 | 19.6k | 76.7k | 0.0k / 0.8k / 75.9k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 51.0k | 270.7k | 0.0k / 6.3k / 264.4k | $0.27 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 37.1k | 128.1k | 0.0k / 2.8k / 125.3k | $0.16 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 36.5k | 103.8k | 0.0k / 0.9k / 103.0k | $0.16 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 28.1k | 105.8k | 0.0k / 1.2k / 104.6k | $0.11 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.9k | 10.8k | 0.0k / 0.9k / 9.9k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 23.5k | 81.5k | 0.0k / 35.3k / 46.2k | $0.03 |

**Per role:** test-writer 2.96M ($2.29) · implementer 1.44M ($1.50) · arbiter 46.1k ($0.11) · spec-reviewer 1.11M ($1.14) · quality-reviewer 398.8k ($0.43) · skeptic 103.8k ($0.16) · fixer 105.8k ($0.11) · lesson-scribe 10.8k ($0.00) · scribe 81.5k ($0.03)

**Chain total:** 6.27M tokens · $5.78 (notional on the Max plan) · 40 agent runs ·
active 0h 42m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 239574 | 39.1k | 0.7 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 8 | 156913 | 35.1k | 0.5 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 132017 | 36.3k | 0.5 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 6 | 91016 | 32.0k | 0.3 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 205307 | 39.0k | 0.7 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 157097 | 34.7k | 0.4 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 399875 | 42.7k | 1.1 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 89236 | 30.8k | 0.3 |
| 01-04/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 3 | 46142 | 24.6k | 0.2 |
| 01-04/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 8 | 132835 | 35.4k | 0.3 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 4 | 87832 | 29.8k | 0.3 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 285037 | 40.3k | 0.7 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 91678 | 32.4k | 0.4 |
| 01-06/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 186713 | 40.2k | 0.9 |
| 01-06/green | implementer | sonnet low | 1 | 1 | success | 8 | 155454 | 32.5k | 0.4 |
| 01-07/red | test-writer | sonnet medium | 2 | 1 | success | 16 | 445585 | 54.7k | 1.5 |
| 01-07/green | implementer | sonnet low | 1 | 1 | success | 9 | 274220 | 43.4k | 0.6 |
| 01-08/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 464251 | 50.7k | 1.1 |
| 01-08/green | implementer | sonnet low | 1 | 1 | success | 7 | 133807 | 35.6k | 0.3 |
| 01-09/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 410002 | 42.8k | 0.9 |
| 01-09/green | implementer | sonnet low | 1 | 1 | success | 8 | 121386 | 32.0k | 0.3 |
| 01-10/red | test-writer | sonnet medium | 2 | 1 | success | 3 | 59373 | 29.7k | 0.2 |
| 01-10/green | implementer | sonnet low | 1 | 1 | success | 6 | 85881 | 29.9k | 0.3 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 95738 | 25.4k | 0.3 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 119887 | 26.8k | 0.4 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 129747 | 28.9k | 0.3 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 104287 | 29.8k | 0.2 |
| review/spec/01-05 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 101593 | 28.0k | 0.2 |
| review/spec/01-06 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 72225 | 26.4k | 0.3 |
| review/spec/01-07 | spec-reviewer | sonnet high | 0 | 1 | success | 17 | 191837 | 37.4k | 0.6 |
| review/spec/01-08 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 127008 | 29.6k | 0.2 |
| review/spec/01-09 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 94771 | 26.7k | 0.2 |
| review/spec/01-10 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 76710 | 19.6k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 270729 | 51.0k | 0.9 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 128119 | 37.1k | 0.4 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 103849 | 36.5k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 6 | 105772 | 28.1k | 0.4 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10791 | 9.9k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 42842 | 23.5k | 1.0 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 38615 | 22.7k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 11 | 0 | 0.0 | 0.0 |  |  |
| green | 10 | 0 | 0.3 | 0.0 |  |  |
| polish | 10 | 0 | 1.0 | 0.1 |  |  |
| check | 10 | 0 | 0.0 | 0.0 |  |  |
| t | 1 | 1 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 11.4 | 9.1 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 0 | 1 | 0 |

## Disputes

| Step | Ruling |
| --- | --- |
| 01-04 | test_wrong |

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 01-04/green/arbiter | t | 1 | 3 passed, 2 failed |  |
