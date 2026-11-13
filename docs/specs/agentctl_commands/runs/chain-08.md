---
tags: [chain-run]
topic: agentctl_commands
chain: "08"
finished: 2026-10-21
cost_usd: 2.91
tokens_m: 3.70
tokens: 3699063
tokens_input: 228
tokens_output: 75890
tokens_cache_read: 3104605
tokens_cache_write: 518340
agent_runs: 19
opus_cost_usd: 0.00
review_cost_usd: 1.38
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 25.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 10.3
deferred_findings: 0
overrides: 0
---
# Chain 08 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 08-01 | green | implementer | 1 | 1 | 8 | 42.0k | 298.1k | 0.0k / 5.0k / 293.1k | $0.21 |
| 08-02 | green | implementer | 1 | 1 | 8 | 42.5k | 300.0k | 0.0k / 4.2k / 295.8k | $0.21 |
| 08-03 | green | implementer | 1 | 1 | 8 | 42.4k | 302.6k | 0.0k / 4.3k / 298.2k | $0.21 |
| 08-04 | green | implementer | 1 | 1 | 7 | 41.1k | 257.7k | 0.0k / 6.0k / 251.7k | $0.22 |
| 08-05 | green | implementer | 1 | 1 | 7 | 43.5k | 267.3k | 0.0k / 6.5k / 260.8k | $0.23 |
| 08-06 | green | implementer | 1 | 1 | 9 | 49.4k | 392.4k | 0.0k / 4.4k / 388.0k | $0.25 |
| 08-07 | red | test-writer | 2 | 1 | 8 | 35.5k | 252.7k | 0.0k / 5.7k / 246.9k | $0.19 |
| review | spec/08-01 | spec-reviewer | — | 1 | 8 | 30.5k | 207.8k | 0.0k / 3.3k / 204.5k | $0.15 |
| review | spec/08-02 | spec-reviewer | — | 1 | 4 | 28.5k | 98.7k | 0.0k / 1.3k / 97.4k | $0.11 |
| review | spec/08-03 | spec-reviewer | — | 1 | 8 | 29.8k | 193.7k | 0.0k / 2.8k / 190.8k | $0.14 |
| review | spec/08-04 | spec-reviewer | — | 1 | 8 | 33.1k | 205.2k | 0.0k / 2.4k / 202.8k | $0.15 |
| review | spec/08-05 | spec-reviewer | — | 1 | 6 | 32.0k | 146.6k | 0.0k / 2.5k / 144.1k | $0.14 |
| review | spec/08-06 | spec-reviewer | — | 1 | 4 | 34.8k | 127.1k | 0.0k / 1.7k / 125.4k | $0.14 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 41.4k | 227.4k | 0.0k / 4.4k / 223.0k | $0.20 |
| review | quality/B2 | quality-reviewer | — | 1 | 7 | 35.5k | 211.5k | 0.0k / 4.1k / 207.4k | $0.17 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 31.1k | 93.2k | 0.0k / 0.6k / 92.6k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 25.1k | 72.1k | 0.0k / 0.7k / 71.4k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.5k | 8.9k | 0.0k / 0.4k / 8.5k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 20.4k | 36.1k | 0.0k / 15.7k / 20.4k | $0.01 |

**Per role:** implementer 1.82M ($1.32) · test-writer 252.7k ($0.19) · spec-reviewer 979.2k ($0.82) · quality-reviewer 438.9k ($0.37) · skeptic 93.2k ($0.11) · fixer 72.1k ($0.08) · lesson-scribe 8.9k ($0.00) · scribe 36.1k ($0.01)

**Chain total:** 3.70M tokens · $2.91 (notional on the Max plan) · 19 agent runs ·
active 0h 25m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 08-01/green | implementer | sonnet low | 1 | 1 | success | 13 | 298126 | 42.0k | 0.8 |
| 08-02/green | implementer | sonnet low | 1 | 1 | success | 16 | 299972 | 42.5k | 0.7 |
| 08-03/green | implementer | sonnet low | 1 | 1 | success | 17 | 302565 | 42.4k | 0.8 |
| 08-04/green | implementer | sonnet low | 1 | 1 | success | 11 | 257684 | 41.1k | 0.8 |
| 08-05/green | implementer | sonnet low | 1 | 1 | success | 13 | 267328 | 43.5k | 0.9 |
| 08-06/green | implementer | sonnet low | 1 | 1 | success | 11 | 392445 | 49.4k | 1.4 |
| 08-07/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 252651 | 35.5k | 0.7 |
| review/spec/08-01 | spec-reviewer | sonnet high | 0 | 1 | success | 15 | 207775 | 30.5k | 0.5 |
| review/spec/08-02 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 98749 | 28.5k | 0.3 |
| review/spec/08-03 | spec-reviewer | sonnet high | 0 | 1 | success | 15 | 193674 | 29.8k | 0.5 |
| review/spec/08-04 | spec-reviewer | sonnet high | 0 | 1 | success | 14 | 205214 | 33.1k | 0.5 |
| review/spec/08-05 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 146640 | 32.0k | 0.4 |
| review/spec/08-06 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 127133 | 34.8k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 227396 | 41.4k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 211491 | 35.5k | 0.7 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 93179 | 31.1k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 72072 | 25.1k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 8863 | 8.5k | 0.0 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 36106 | 20.4k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 6 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.5 | 0.1 |  |  |
| check | 7 | 0 | 0.0 | 0.0 |  |  |
| red | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.3 | 6.3 | 26 | 24 |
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
