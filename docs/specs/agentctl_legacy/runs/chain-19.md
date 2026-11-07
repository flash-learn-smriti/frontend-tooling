---
tags: [chain-run]
topic: agentctl_legacy
chain: "19"
finished: 2026-11-07
cost_usd: 1.11
tokens_m: 1.25
tokens: 1247074
tokens_input: 88
tokens_output: 16650
tokens_cache_read: 1019411
tokens_cache_write: 210925
agent_runs: 10
opus_cost_usd: 0.00
review_cost_usd: 0.58
gate_failures: 0
halts: 0
max_rung: 1
runs: 1
active_minutes: 12.2
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 6.8
deferred_findings: 0
overrides: 0
---
# Chain 19 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 19-01 | green | implementer | 1 | 1 | 5 | 28.6k | 137.3k | 0.0k / 1.5k / 135.8k | $0.11 |
| 19-02 | green | implementer | 1 | 1 | 8 | 31.1k | 233.3k | 0.0k / 2.3k / 231.0k | $0.14 |
| 19-03 | green | implementer | 1 | 1 | 7 | 38.0k | 217.2k | 0.0k / 3.5k / 213.7k | $0.17 |
| 19-04 | green | implementer | 1 | 1 | 5 | 28.2k | 135.4k | 0.0k / 1.4k / 134.0k | $0.11 |
| review | spec/19-01 | spec-reviewer | — | 1 | 3 | 20.8k | 62.2k | 0.0k / 1.3k / 60.8k | $0.07 |
| review | spec/19-02 | spec-reviewer | — | 1 | 2 | 20.8k | 41.4k | 0.0k / 0.8k / 40.6k | $0.07 |
| review | spec/19-03 | spec-reviewer | — | 1 | 2 | 21.1k | 41.7k | 0.0k / 0.6k / 41.1k | $0.07 |
| review | spec/19-04 | spec-reviewer | — | 1 | 3 | 21.1k | 61.1k | 0.0k / 1.0k / 60.2k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 5 | 39.4k | 183.4k | 0.0k / 2.5k / 180.9k | $0.17 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 34.2k | 134.0k | 0.0k / 1.7k / 132.2k | $0.14 |

**Per role:** implementer 723.2k ($0.53) · spec-reviewer 206.5k ($0.28) · quality-reviewer 317.4k ($0.31)

**Chain total:** 1.25M tokens · $1.11 (notional on the Max plan) · 10 agent runs ·
active 0h 12m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 19-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 137269 | 28.6k | 0.3 |
| 19-02/green | implementer | sonnet low | 1 | 1 | success | 9 | 233288 | 31.1k | 0.6 |
| 19-03/green | implementer | sonnet low | 1 | 1 | success | 14 | 217240 | 38.0k | 0.5 |
| 19-04/green | implementer | sonnet low | 1 | 1 | success | 6 | 135445 | 28.2k | 0.3 |
| review/spec/19-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 62153 | 20.8k | 0.2 |
| review/spec/19-02 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 41445 | 20.8k | 0.1 |
| review/spec/19-03 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 41740 | 21.1k | 0.1 |
| review/spec/19-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 61114 | 21.1k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 183387 | 39.4k | 0.3 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 133993 | 34.2k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 4 | 0 | 0.3 | 0.1 |  |  |
| polish | 4 | 0 | 0.4 | 0.1 |  |  |
| check | 4 | 0 | 0.1 | 0.1 |  |  |
| chain-gate | 1 | 0 | 6.0 | 6.0 | 26 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 0 | 0 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
