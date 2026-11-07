---
tags: [chain-run]
topic: agentctl_legacy
chain: "20"
finished: 2026-11-07
cost_usd: 1.28
tokens_m: 1.25
tokens: 1248427
tokens_input: 104
tokens_output: 18672
tokens_cache_read: 981023
tokens_cache_write: 248628
agent_runs: 11
opus_cost_usd: 0.00
review_cost_usd: 0.61
gate_failures: 0
halts: 0
max_rung: 2
runs: 1
active_minutes: 12.4
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 6.6
deferred_findings: 0
overrides: 0
---
# Chain 20 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 20-01 | green | implementer | 1 | 1 | 6 | 30.9k | 170.6k | 0.0k / 2.3k / 168.4k | $0.13 |
| 20-02 | red | test-writer | 2 | 1 | 3 | 28.5k | 84.2k | 0.0k / 1.0k / 83.2k | $0.11 |
| 20-02 | green | implementer | 1 | 1 | 3 | 27.7k | 78.1k | 0.0k / 0.8k / 77.3k | $0.09 |
| 20-03 | red | test-writer | 2 | 1 | 3 | 29.0k | 85.2k | 0.0k / 1.4k / 83.8k | $0.10 |
| 20-03 | green | implementer | 1 | 1 | 5 | 28.5k | 135.6k | 0.0k / 1.2k / 134.5k | $0.11 |
| 20-04 | green | implementer | 1 | 1 | 4 | 32.2k | 114.4k | 0.0k / 2.1k / 112.3k | $0.13 |
| review | spec/20-01 | spec-reviewer | — | 1 | 3 | 27.3k | 74.1k | 0.0k / 1.7k / 72.4k | $0.10 |
| review | spec/20-02 | spec-reviewer | — | 1 | 4 | 25.3k | 94.5k | 0.0k / 1.0k / 93.4k | $0.09 |
| review | spec/20-03 | spec-reviewer | — | 1 | 4 | 24.2k | 88.0k | 0.0k / 1.1k / 87.0k | $0.09 |
| review | spec/20-04 | spec-reviewer | — | 1 | 6 | 28.1k | 150.1k | 0.0k / 1.7k / 148.4k | $0.11 |
| review | quality/B1 | quality-reviewer | — | 1 | 5 | 46.3k | 173.6k | 0.0k / 4.5k / 169.1k | $0.22 |

**Per role:** implementer 498.8k ($0.46) · test-writer 169.4k ($0.21) · spec-reviewer 406.7k ($0.40) · quality-reviewer 173.6k ($0.22)

**Chain total:** 1.25M tokens · $1.28 (notional on the Max plan) · 11 agent runs ·
active 0h 12m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 20-01/green | implementer | sonnet low | 1 | 1 | success | 7 | 170623 | 30.9k | 0.4 |
| 20-02/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 84210 | 28.5k | 0.2 |
| 20-02/green | implementer | sonnet low | 1 | 1 | success | 5 | 78116 | 27.7k | 0.1 |
| 20-03/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 85213 | 29.0k | 0.2 |
| 20-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 135619 | 28.5k | 0.3 |
| 20-04/green | implementer | sonnet low | 1 | 1 | success | 6 | 114405 | 32.2k | 0.3 |
| review/spec/20-01 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 74073 | 27.3k | 0.2 |
| review/spec/20-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 94456 | 25.3k | 0.2 |
| review/spec/20-03 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 88036 | 24.2k | 0.1 |
| review/spec/20-04 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 150087 | 28.1k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 173589 | 46.3k | 0.5 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 4 | 0 | 0.2 | 0.1 |  |  |
| polish | 4 | 0 | 0.4 | 0.1 |  |  |
| check | 4 | 0 | 0.1 | 0.1 |  |  |
| red | 2 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 5.9 | 5.9 | 26 | 0 |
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
