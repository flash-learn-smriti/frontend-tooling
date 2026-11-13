---
tags: [chain-run]
topic: agentctl_constraints
chain: "02"
finished: 2026-11-09
cost_usd: 2.34
tokens_m: 2.57
tokens: 2566465
tokens_input: 184
tokens_output: 68854
tokens_cache_read: 2030348
tokens_cache_write: 467079
agent_runs: 19
opus_cost_usd: 0.00
review_cost_usd: 0.63
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 17.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 6.6
deferred_findings: 0
overrides: 0
---
# Chain 02 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 02-01 | red | test-writer | 2 | 1 | 6 | 38.7k | 213.7k | 0.0k / 5.3k / 208.3k | $0.19 |
| 02-01 | green | implementer | 1 | 2 | 7 | 32.3k | 214.7k | 0.0k / 3.1k / 211.6k | $0.24 |
| 02-01 | green/arbiter | arbiter | — | 1 | 2 | 21.7k | 43.3k | 0.0k / 1.2k / 42.2k | $0.10 |
| 02-01 | green/red-fix | test-writer | 2 | 1 | 3 | 32.2k | 94.5k | 0.0k / 0.7k / 93.7k | $0.11 |
| 02-02 | red | test-writer | 2 | 1 | 7 | 44.5k | 278.3k | 0.0k / 4.9k / 273.3k | $0.22 |
| 02-02 | green | implementer | 1 | 1 | 5 | 39.1k | 182.3k | 0.0k / 3.0k / 179.3k | $0.17 |
| 02-03 | red | test-writer | 2 | 1 | 6 | 42.4k | 229.3k | 0.0k / 5.5k / 223.8k | $0.21 |
| 02-03 | green | implementer | 1 | 1 | 4 | 34.0k | 130.9k | 0.0k / 1.3k / 129.6k | $0.13 |
| 02-04 | red | test-writer | 2 | 1 | 7 | 40.1k | 250.8k | 0.0k / 4.5k / 246.3k | $0.19 |
| 02-04 | green | implementer | 1 | 1 | 4 | 32.5k | 124.8k | 0.0k / 1.2k / 123.6k | $0.12 |
| review | spec/02-01 | spec-reviewer | — | 1 | 4 | 25.9k | 97.6k | 0.0k / 1.2k / 96.4k | $0.10 |
| review | spec/02-02 | spec-reviewer | — | 1 | 6 | 31.6k | 162.4k | 0.0k / 1.7k / 160.6k | $0.13 |
| review | spec/02-03 | spec-reviewer | — | 1 | 5 | 29.6k | 133.5k | 0.0k / 1.8k / 131.7k | $0.12 |
| review | spec/02-04 | spec-reviewer | — | 1 | 5 | 30.6k | 132.1k | 0.0k / 1.3k / 130.8k | $0.12 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 37.0k | 200.2k | 0.0k / 3.1k / 197.1k | $0.17 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.4k | 10.1k | 0.0k / 0.7k / 9.4k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 23.3k | 68.0k | 0.0k / 28.3k / 39.7k | $0.02 |

**Per role:** test-writer 1.07M ($0.92) · implementer 652.7k ($0.66) · arbiter 43.3k ($0.10) · spec-reviewer 525.6k ($0.46) · quality-reviewer 200.2k ($0.17) · lesson-scribe 10.1k ($0.00) · scribe 68.0k ($0.02)

**Chain total:** 2.57M tokens · $2.34 (notional on the Max plan) · 19 agent runs ·
active 0h 17m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 02-01/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 213702 | 38.7k | 0.6 |
| 02-01/green | implementer | sonnet low | 1 | 1 | success | 5 | 121880 | 32.0k | 0.3 |
| 02-01/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 3 | 43335 | 21.7k | 0.2 |
| 02-01/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 4 | 94472 | 32.2k | 0.1 |
| 02-01/green | implementer | sonnet low | 1 | 1 | success | 5 | 92790 | 32.3k | 0.3 |
| 02-02/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 278272 | 44.5k | 0.6 |
| 02-02/green | implementer | sonnet low | 1 | 1 | success | 12 | 182265 | 39.1k | 0.5 |
| 02-03/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 229317 | 42.4k | 0.6 |
| 02-03/green | implementer | sonnet low | 1 | 1 | success | 7 | 130897 | 34.0k | 0.2 |
| 02-04/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 250781 | 40.1k | 0.6 |
| 02-04/green | implementer | sonnet low | 1 | 1 | success | 8 | 124832 | 32.5k | 0.3 |
| review/spec/02-01 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 97640 | 25.9k | 0.2 |
| review/spec/02-02 | spec-reviewer | sonnet high | 0 | 1 | success | 12 | 162403 | 31.6k | 0.3 |
| review/spec/02-03 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 133525 | 29.6k | 0.3 |
| review/spec/02-04 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 132058 | 30.6k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 200190 | 37.0k | 0.4 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10072 | 9.4k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 26950 | 16.4k | 0.6 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 41084 | 23.3k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| t | 1 | 1 | 0.0 | 0.0 |  |  |
| green | 4 | 0 | 0.1 | 0.0 |  |  |
| polish | 4 | 0 | 0.4 | 0.1 |  |  |
| check | 4 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 6.1 | 6.1 | 26 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 0 | 0 | 0 | 0 |

## Disputes

| Step | Ruling |
| --- | --- |
| 02-01 | test_wrong |

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 02-01/green/arbiter | t | 1 | 5 passed, 1 failed |  |
