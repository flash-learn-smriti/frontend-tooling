---
tags: [chain-run]
topic: agentctl_integration_test
chain: "04"
finished: 2026-11-30
cost_usd: 1.95
tokens_m: 2.21
tokens: 2211137
tokens_input: 184
tokens_output: 33917
tokens_cache_read: 1819813
tokens_cache_write: 357223
agent_runs: 16
opus_cost_usd: 0.00
review_cost_usd: 0.58
gate_failures: 0
halts: 0
max_rung: 2
runs: 2
active_minutes: 14.4
halted_minutes: 0.9
slept_minutes: 0.0
gate_minutes: 6.1
deferred_findings: 0
overrides: 0
---
# Chain 04 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 04-01 | red | test-writer | 2 | 1 | 10 | 43.9k | 382.0k | 0.0k / 6.3k / 375.6k | $0.24 |
| 04-01 | green | implementer | 1 | 1 | 4 | 26.2k | 98.5k | 0.0k / 0.8k / 97.7k | $0.09 |
| 04-02 | red | test-writer | 2 | 1 | 5 | 34.9k | 149.1k | 0.0k / 3.1k / 146.0k | $0.15 |
| 04-02 | green | implementer | 1 | 1 | 6 | 29.3k | 163.2k | 0.0k / 2.4k / 160.8k | $0.12 |
| 04-03 | red | test-writer | 2 | 1 | 6 | 30.9k | 157.1k | 0.0k / 3.5k / 153.6k | $0.14 |
| 04-03 | green | implementer | 1 | 1 | 4 | 25.2k | 93.7k | 0.0k / 0.8k / 92.8k | $0.09 |
| 04-04 | red | test-writer | 2 | 1 | 9 | 42.6k | 299.9k | 0.0k / 6.1k / 293.8k | $0.22 |
| 04-04 | green | implementer | 1 | 1 | 4 | 28.0k | 105.5k | 0.0k / 1.1k / 104.4k | $0.10 |
| 04-05 | red | test-writer | 2 | 1 | 4 | 29.4k | 102.5k | 0.0k / 1.5k / 101.0k | $0.11 |
| 04-05 | green | implementer | 1 | 1 | 4 | 30.4k | 115.2k | 0.0k / 1.1k / 114.1k | $0.11 |
| review | spec/04-01 | spec-reviewer | — | 1 | 4 | 21.8k | 83.7k | 0.0k / 0.8k / 82.9k | $0.07 |
| review | spec/04-02 | spec-reviewer | — | 1 | 4 | 26.0k | 92.7k | 0.0k / 1.1k / 91.5k | $0.10 |
| review | spec/04-03 | spec-reviewer | — | 1 | 4 | 27.8k | 92.6k | 0.0k / 1.2k / 91.3k | $0.10 |
| review | spec/04-04 | spec-reviewer | — | 1 | 3 | 26.3k | 66.9k | 0.0k / 1.3k / 65.6k | $0.10 |
| review | spec/04-05 | spec-reviewer | — | 1 | 4 | 24.6k | 89.1k | 0.0k / 0.7k / 88.3k | $0.09 |
| review | quality/B1 | quality-reviewer | — | 1 | 4 | 33.1k | 119.4k | 0.0k / 1.7k / 117.7k | $0.13 |

**Per role:** test-writer 1.09M ($0.85) · implementer 576.1k ($0.51) · spec-reviewer 424.9k ($0.45) · quality-reviewer 119.4k ($0.13)

**Chain total:** 2.21M tokens · $1.95 (notional on the Max plan) · 16 agent runs ·
active 0h 14m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 04-01/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 381997 | 43.9k | 0.8 |
| 04-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 98512 | 26.2k | 0.2 |
| 04-02/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 149098 | 34.9k | 0.4 |
| 04-02/green | implementer | sonnet low | 1 | 1 | success | 9 | 163248 | 29.3k | 0.4 |
| 04-03/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 157120 | 30.9k | 0.4 |
| 04-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 93671 | 25.2k | 0.1 |
| 04-04/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 299933 | 42.6k | 0.8 |
| 04-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 105484 | 28.0k | 0.2 |
| 04-05/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 102530 | 29.4k | 0.2 |
| 04-05/green | implementer | sonnet low | 1 | 1 | success | 6 | 115164 | 30.4k | 0.1 |
| review/spec/04-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 83736 | 21.8k | 0.1 |
| review/spec/04-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 92691 | 26.0k | 0.1 |
| review/spec/04-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 92572 | 27.8k | 0.1 |
| review/spec/04-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 66878 | 26.3k | 0.1 |
| review/spec/04-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 89061 | 24.6k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 119442 | 33.1k | 0.3 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| green | 5 | 0 | 0.3 | 0.1 |  |  |
| polish | 5 | 0 | 0.5 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 5.3 | 5.3 | 26 | 0 |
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
