---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "05"
finished: 2026-10-24
cost_usd: 2.38
tokens_m: 3.31
tokens: 3307429
tokens_input: 172
tokens_output: 69052
tokens_cache_read: 2882750
tokens_cache_write: 355455
agent_runs: 11
opus_cost_usd: 0.00
review_cost_usd: 0.59
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 22.1
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 10.4
deferred_findings: 0
overrides: 0
---
# Chain 05 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 05-01 | red | test-writer | 2 | 1 | 7 | 43.9k | 256.0k | 0.0k / 7.6k / 248.4k | $0.24 |
| 05-02 | red | test-writer | 2 | 1 | 10 | 55.8k | 438.4k | 0.0k / 10.8k / 427.6k | $0.34 |
| 05-03 | red | test-writer | 2 | 1 | 12 | 48.4k | 466.7k | 0.0k / 10.4k / 456.2k | $0.31 |
| 05-04 | red | test-writer | 2 | 1 | 18 | 56.7k | 810.9k | 0.0k / 15.5k / 795.4k | $0.42 |
| 05-05 | red | test-writer | 2 | 1 | 10 | 46.5k | 394.9k | 0.0k / 10.1k / 384.7k | $0.29 |
| 05-06 | red | test-writer | 2 | 1 | 8 | 38.7k | 273.5k | 0.0k / 4.8k / 268.7k | $0.19 |
| review | quality/B1 | quality-reviewer | — | 1 | 8 | 45.7k | 315.2k | 0.0k / 3.9k / 311.3k | $0.22 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 34.7k | 114.3k | 0.0k / 3.4k / 111.0k | $0.15 |
| review | quality/B1-skeptic | skeptic | — | 1 | 5 | 31.0k | 150.9k | 0.0k / 1.2k / 149.7k | $0.12 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 27.1k | 77.3k | 0.0k / 0.9k / 76.5k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.8k | 9.4k | 0.0k / 0.6k / 8.8k | $0.00 |

**Per role:** test-writer 2.64M ($1.78) · quality-reviewer 429.5k ($0.38) · skeptic 150.9k ($0.12) · fixer 77.3k ($0.09) · lesson-scribe 9.4k ($0.00)

**Chain total:** 3.31M tokens · $2.38 (notional on the Max plan) · 11 agent runs ·
active 0h 22m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 05-01/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 255969 | 43.9k | 0.8 |
| 05-02/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 438403 | 55.8k | 1.3 |
| 05-03/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 466714 | 48.4k | 1.1 |
| 05-04/red | test-writer | sonnet medium | 2 | 1 | success | 22 | 810883 | 56.7k | 1.9 |
| 05-05/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 394869 | 46.5k | 1.1 |
| 05-06/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 273496 | 38.7k | 0.6 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 315153 | 45.7k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 114333 | 34.7k | 0.4 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 150906 | 31.0k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 77339 | 27.1k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9364 | 8.8k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 6 | 0 | 0.0 | 0.0 |  |  |
| polish | 6 | 0 | 0.5 | 0.1 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.9 | 6.7 | 26 | 24 |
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
