---
tags: [chain-run]
topic: agentctl_dep
chain: "01"
finished: 2026-10-22
cost_usd: 2.19
tokens_m: 2.49
tokens: 2493355
tokens_input: 172
tokens_output: 42737
tokens_cache_read: 2060417
tokens_cache_write: 390029
agent_runs: 16
opus_cost_usd: 0.00
review_cost_usd: 0.64
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 23.6
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 9.6
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 5 | 33.2k | 148.1k | 0.0k / 3.8k / 144.2k | $0.18 |
| 01-01 | green | implementer | 1 | 1 | 10 | 33.8k | 309.9k | 0.0k / 3.2k / 306.7k | $0.19 |
| 01-02 | red | test-writer | 2 | 1 | 6 | 34.7k | 184.1k | 0.0k / 4.2k / 179.9k | $0.16 |
| 01-02 | green | implementer | 1 | 1 | 6 | 30.6k | 174.6k | 0.0k / 2.5k / 172.1k | $0.13 |
| 01-03 | red | test-writer | 2 | 1 | 7 | 36.8k | 228.0k | 0.0k / 5.7k / 222.3k | $0.19 |
| 01-03 | green | implementer | 1 | 1 | 7 | 35.6k | 236.7k | 0.0k / 2.8k / 233.9k | $0.16 |
| 01-04 | red | test-writer | 2 | 1 | 5 | 31.0k | 142.6k | 0.0k / 3.1k / 139.5k | $0.13 |
| 01-04 | green | implementer | 1 | 1 | 3 | 29.5k | 85.4k | 0.0k / 1.2k / 84.2k | $0.11 |
| 01-05 | red | test-writer | 2 | 1 | 6 | 34.8k | 190.3k | 0.0k / 3.9k / 186.3k | $0.16 |
| 01-05 | green | implementer | 1 | 1 | 5 | 32.5k | 153.0k | 0.0k / 1.8k / 151.2k | $0.13 |
| review | spec/01-01 | spec-reviewer | — | 1 | 4 | 21.2k | 81.3k | 0.0k / 1.1k / 80.2k | $0.10 |
| review | spec/01-02 | spec-reviewer | — | 1 | 4 | 21.9k | 82.7k | 0.0k / 1.5k / 81.2k | $0.08 |
| review | spec/01-03 | spec-reviewer | — | 1 | 3 | 25.0k | 66.9k | 0.0k / 1.5k / 65.4k | $0.09 |
| review | spec/01-04 | spec-reviewer | — | 1 | 3 | 20.1k | 57.6k | 0.0k / 0.7k / 56.9k | $0.06 |
| review | spec/01-05 | spec-reviewer | — | 1 | 5 | 27.1k | 115.1k | 0.0k / 1.4k / 113.7k | $0.10 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 38.0k | 237.1k | 0.0k / 4.4k / 232.7k | $0.20 |

**Per role:** test-writer 893.0k ($0.83) · implementer 959.6k ($0.72) · spec-reviewer 403.7k ($0.45) · quality-reviewer 237.1k ($0.20)

**Chain total:** 2.49M tokens · $2.19 (notional on the Max plan) · 16 agent runs ·
active 0h 23m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 148055 | 33.2k | 0.5 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 11 | 309941 | 33.8k | 4.9 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 184139 | 34.7k | 0.5 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 7 | 174583 | 30.6k | 0.5 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 228019 | 36.8k | 0.7 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 10 | 236671 | 35.6k | 0.5 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 142577 | 31.0k | 0.4 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 85388 | 29.5k | 0.2 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 190251 | 34.8k | 0.5 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 8 | 152981 | 32.5k | 0.3 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 81340 | 21.2k | 0.2 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 82694 | 21.9k | 0.3 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 66881 | 25.0k | 0.2 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 57612 | 20.1k | 0.2 |
| review/spec/01-05 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 115136 | 27.1k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 12 | 237087 | 38.0k | 0.6 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| green | 5 | 0 | 0.2 | 0.0 |  |  |
| polish | 5 | 0 | 0.4 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 9.0 | 9.0 | 25 | 0 |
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
