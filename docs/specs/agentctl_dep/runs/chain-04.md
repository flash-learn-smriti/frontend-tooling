---
tags: [chain-run]
topic: agentctl_dep
chain: "04"
finished: 2026-10-22
cost_usd: 2.42
tokens_m: 2.84
tokens: 2836074
tokens_input: 196
tokens_output: 49917
tokens_cache_read: 2301936
tokens_cache_write: 484025
agent_runs: 23
opus_cost_usd: 0.00
review_cost_usd: 0.80
gate_failures: 0
halts: 0
max_rung: 2
runs: 2
active_minutes: 26.5
halted_minutes: 1.1
slept_minutes: 0.0
gate_minutes: 8.2
deferred_findings: 0
overrides: 0
---
# Chain 04 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 04-01 | red | test-writer | 2 | 1 | 13 | 43.0k | 495.3k | 0.0k / 4.5k / 490.7k | $0.23 |
| 04-01 | green | implementer | 1 | 1 | 4 | 34.4k | 131.7k | 0.0k / 1.7k / 130.0k | $0.13 |
| 04-02 | red | test-writer | 2 | 1 | 14 | 41.3k | 472.4k | 0.0k / 5.7k / 466.6k | $0.23 |
| 04-02 | green | implementer | 1 | 1 | 4 | 34.5k | 132.0k | 0.0k / 1.8k / 130.3k | $0.14 |
| 04-03 | red | test-writer | 2 | 1 | 3 | 32.9k | 90.5k | 0.0k / 1.3k / 89.1k | $0.12 |
| 04-03 | green | implementer | 1 | 1 | 3 | 28.1k | 83.0k | 0.0k / 0.6k / 82.4k | $0.09 |
| 04-04 | red | test-writer | 2 | 1 | 4 | 32.1k | 119.4k | 0.0k / 1.5k / 117.9k | $0.12 |
| 04-04 | green | implementer | 1 | 1 | 4 | 32.3k | 122.0k | 0.0k / 1.4k / 120.5k | $0.12 |
| 04-05 | red | test-writer | 2 | 1 | 3 | 29.2k | 83.7k | 0.0k / 0.9k / 82.8k | $0.10 |
| 04-05 | green | implementer | 1 | 1 | 5 | 29.7k | 140.1k | 0.0k / 1.6k / 138.5k | $0.12 |
| 04-06 | red | test-writer | 2 | 1 | 4 | 29.0k | 108.9k | 0.0k / 1.0k / 107.9k | $0.10 |
| 04-06 | green | implementer | 1 | 1 | 4 | 28.7k | 110.0k | 0.0k / 0.6k / 109.4k | $0.10 |
| review | spec/04-01 | spec-reviewer | — | 1 | 4 | 26.1k | 91.4k | 0.0k / 1.0k / 90.4k | $0.09 |
| review | spec/04-02 | spec-reviewer | — | 1 | 3 | 26.4k | 69.0k | 0.0k / 1.0k / 68.0k | $0.09 |
| review | spec/04-03 | spec-reviewer | — | 1 | 4 | 25.3k | 86.1k | 0.0k / 1.0k / 85.1k | $0.09 |
| review | spec/04-04 | spec-reviewer | — | 1 | 4 | 24.1k | 82.1k | 0.0k / 1.3k / 80.8k | $0.09 |
| review | spec/04-05 | spec-reviewer | — | 1 | 3 | 18.7k | 55.8k | 0.0k / 0.6k / 55.2k | $0.06 |
| review | spec/04-06 | spec-reviewer | — | 1 | 3 | 20.7k | 54.7k | 0.0k / 0.6k / 54.0k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 30.4k | 87.8k | 0.0k / 2.3k / 85.5k | $0.12 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 28.4k | 80.9k | 0.0k / 1.2k / 79.7k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 23.5k | 92.6k | 0.0k / 1.0k / 91.6k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.5k | 8.9k | 0.0k / 0.4k / 8.5k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 21.1k | 37.8k | 0.0k / 16.8k / 21.1k | $0.01 |

**Per role:** test-writer 1.37M ($0.90) · implementer 718.9k ($0.70) · spec-reviewer 439.0k ($0.49) · quality-reviewer 87.8k ($0.12) · skeptic 80.9k ($0.11) · fixer 92.6k ($0.08) · lesson-scribe 8.9k ($0.00) · scribe 37.8k ($0.01)

**Chain total:** 2.84M tokens · $2.42 (notional on the Max plan) · 23 agent runs ·
active 0h 26m · halted 0h 1m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 04-01/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 495281 | 43.0k | 7.0 |
| 04-01/green | implementer | sonnet low | 1 | 1 | success | 9 | 131714 | 34.4k | 0.3 |
| 04-02/red | test-writer | sonnet medium | 2 | 1 | error_max_structured_output_retries | 18 | 472401 | 41.3k | 1.2 |
| 04-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 132046 | 34.5k | 0.5 |
| 04-03/red | test-writer | sonnet medium | 2 | 1 | success | 5 | 90462 | 32.9k | 0.3 |
| 04-03/green | implementer | sonnet low | 1 | 1 | success | 4 | 83011 | 28.1k | 0.1 |
| 04-04/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 119400 | 32.1k | 0.4 |
| 04-04/green | implementer | sonnet low | 1 | 1 | success | 7 | 121955 | 32.3k | 0.4 |
| 04-05/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 83726 | 29.2k | 0.2 |
| 04-05/green | implementer | sonnet low | 1 | 1 | success | 10 | 140125 | 29.7k | 0.5 |
| 04-06/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 108941 | 29.0k | 0.3 |
| 04-06/green | implementer | sonnet low | 1 | 1 | success | 5 | 109999 | 28.7k | 0.4 |
| review/spec/04-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 91427 | 26.1k | 0.1 |
| review/spec/04-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 69001 | 26.4k | 0.2 |
| review/spec/04-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 86087 | 25.3k | 0.2 |
| review/spec/04-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 82063 | 24.1k | 0.3 |
| review/spec/04-05 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 55800 | 18.7k | 0.1 |
| review/spec/04-06 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 54651 | 20.7k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 87824 | 30.4k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 80857 | 28.4k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 92563 | 23.5k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 8900 | 8.5k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 37840 | 21.1k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 6 | 0 | 0.0 | 0.0 |  |  |
| green | 6 | 0 | 0.2 | 0.1 |  |  |
| polish | 6 | 0 | 0.6 | 0.1 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 7.4 | 6.5 | 25 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 0 | 1 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
