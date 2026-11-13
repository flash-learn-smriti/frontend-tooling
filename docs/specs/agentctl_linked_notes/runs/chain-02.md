---
tags: [chain-run]
topic: agentctl_linked_notes
chain: "02"
finished: 2026-10-30
cost_usd: 2.62
tokens_m: 2.97
tokens: 2968264
tokens_input: 214
tokens_output: 78362
tokens_cache_read: 2381523
tokens_cache_write: 508165
agent_runs: 21
opus_cost_usd: 0.00
review_cost_usd: 0.90
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 22.7
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 8.2
deferred_findings: 0
overrides: 0
---
# Chain 02 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 02-01 | red | test-writer | 2 | 1 | 4 | 29.1k | 106.2k | 0.0k / 1.8k / 104.3k | $0.12 |
| 02-01 | green | implementer | 1 | 1 | 3 | 30.2k | 87.4k | 0.0k / 1.1k / 86.3k | $0.14 |
| 02-02 | red | test-writer | 2 | 1 | 9 | 39.7k | 303.3k | 0.0k / 6.0k / 297.3k | $0.21 |
| 02-02 | green | implementer | 1 | 1 | 7 | 39.3k | 255.2k | 0.0k / 3.1k / 252.2k | $0.18 |
| 02-03 | red | test-writer | 2 | 1 | 8 | 40.4k | 277.6k | 0.0k / 6.4k / 271.1k | $0.22 |
| 02-03 | green | implementer | 1 | 1 | 5 | 36.4k | 171.1k | 0.0k / 1.7k / 169.4k | $0.15 |
| 02-04 | red | test-writer | 2 | 1 | 6 | 36.2k | 192.7k | 0.0k / 5.0k / 187.7k | $0.18 |
| 02-04 | green | implementer | 1 | 1 | 6 | 33.0k | 186.6k | 0.0k / 2.0k / 184.6k | $0.14 |
| 02-05 | red | test-writer | 2 | 1 | 10 | 38.3k | 324.5k | 0.0k / 5.2k / 319.3k | $0.20 |
| 02-05 | green | implementer | 1 | 1 | 6 | 39.6k | 216.4k | 0.0k / 3.1k / 213.3k | $0.18 |
| review | spec/02-01 | spec-reviewer | — | 1 | 2 | 23.9k | 43.3k | 0.0k / 0.6k / 42.7k | $0.08 |
| review | spec/02-02 | spec-reviewer | — | 1 | 4 | 29.8k | 100.4k | 0.0k / 1.6k / 98.7k | $0.12 |
| review | spec/02-03 | spec-reviewer | — | 1 | 4 | 32.6k | 112.7k | 0.0k / 1.2k / 111.5k | $0.12 |
| review | spec/02-04 | spec-reviewer | — | 1 | 2 | 27.7k | 47.7k | 0.0k / 0.8k / 46.9k | $0.09 |
| review | spec/02-05 | spec-reviewer | — | 1 | 3 | 22.2k | 64.2k | 0.0k / 0.9k / 63.3k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 5 | 35.4k | 161.8k | 0.0k / 3.4k / 158.4k | $0.16 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 28.7k | 113.1k | 0.0k / 1.2k / 112.0k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 33.9k | 125.6k | 0.0k / 2.9k / 122.7k | $0.14 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.9k | 9.4k | 0.0k / 0.5k / 8.9k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 22.0k | 68.9k | 0.0k / 29.8k / 39.1k | $0.02 |

**Per role:** test-writer 1.20M ($0.92) · implementer 916.8k ($0.78) · spec-reviewer 368.3k ($0.48) · quality-reviewer 161.8k ($0.16) · skeptic 113.1k ($0.11) · fixer 125.6k ($0.14) · lesson-scribe 9.4k ($0.00) · scribe 68.9k ($0.02)

**Chain total:** 2.97M tokens · $2.62 (notional on the Max plan) · 21 agent runs ·
active 0h 22m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 02-01/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 106161 | 29.1k | 0.5 |
| 02-01/green | implementer | sonnet low | 1 | 1 | success | 5 | 87414 | 30.2k | 0.3 |
| 02-02/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 303316 | 39.7k | 1.1 |
| 02-02/green | implementer | sonnet low | 1 | 1 | success | 11 | 255239 | 39.3k | 0.6 |
| 02-03/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 277566 | 40.4k | 1.2 |
| 02-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 171139 | 36.4k | 0.4 |
| 02-04/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 192690 | 36.2k | 0.6 |
| 02-04/green | implementer | sonnet low | 1 | 1 | success | 7 | 186633 | 33.0k | 0.3 |
| 02-05/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 324520 | 38.3k | 0.7 |
| 02-05/green | implementer | sonnet low | 1 | 1 | success | 15 | 216382 | 39.6k | 0.4 |
| review/spec/02-01 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 43275 | 23.9k | 0.2 |
| review/spec/02-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 100397 | 29.8k | 0.3 |
| review/spec/02-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 112724 | 32.6k | 0.3 |
| review/spec/02-04 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 47688 | 27.7k | 0.1 |
| review/spec/02-05 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 64203 | 22.2k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 161826 | 35.4k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 113148 | 28.7k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 125627 | 33.9k | 0.5 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9445 | 8.9k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 30061 | 17.1k | 0.7 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 38810 | 22.0k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| green | 5 | 0 | 0.2 | 0.1 |  |  |
| polish | 5 | 0 | 0.4 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 7.6 | 5.5 | 26 | 24 |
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
