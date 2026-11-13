---
tags: [chain-run]
topic: agentctl_legacy
chain: "08"
finished: 2026-11-06
cost_usd: 2.23
tokens_m: 2.64
tokens: 2639332
tokens_input: 192
tokens_output: 35803
tokens_cache_read: 2190274
tokens_cache_write: 413063
agent_runs: 15
opus_cost_usd: 0.00
review_cost_usd: 1.04
gate_failures: 0
halts: 0
max_rung: 1
runs: 2
active_minutes: 16.9
halted_minutes: 946.1
slept_minutes: 0.0
gate_minutes: 7.3
deferred_findings: 0
overrides: 0
---
# Chain 08 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 08-01 | green | implementer | 1 | 1 | 8 | 43.6k | 307.5k | 0.0k / 6.2k / 301.3k | $0.26 |
| 08-02 | green | implementer | 1 | 1 | 4 | 34.5k | 128.8k | 0.0k / 1.7k / 127.1k | $0.13 |
| 08-03 | green | implementer | 1 | 1 | 5 | 33.3k | 155.8k | 0.0k / 1.4k / 154.4k | $0.13 |
| 08-04 | green | implementer | 1 | 1 | 6 | 32.2k | 181.9k | 0.0k / 1.7k / 180.2k | $0.13 |
| 08-05 | green | implementer | 1 | 1 | 5 | 38.7k | 176.6k | 0.0k / 3.0k / 173.6k | $0.17 |
| 08-06 | green | implementer | 1 | 1 | 12 | 45.3k | 465.5k | 0.0k / 4.2k / 461.3k | $0.23 |
| 08-07 | green | implementer | 1 | 1 | 5 | 32.7k | 153.2k | 0.0k / 1.8k / 151.4k | $0.13 |
| review | spec/08-01 | spec-reviewer | — | 1 | 8 | 35.6k | 240.5k | 0.0k / 4.0k / 236.5k | $0.20 |
| review | spec/08-02 | spec-reviewer | — | 1 | 2 | 21.9k | 41.0k | 0.0k / 0.7k / 40.3k | $0.07 |
| review | spec/08-03 | spec-reviewer | — | 1 | 3 | 23.6k | 63.1k | 0.0k / 1.0k / 62.0k | $0.08 |
| review | spec/08-04 | spec-reviewer | — | 1 | 4 | 23.4k | 80.4k | 0.0k / 1.3k / 79.1k | $0.09 |
| review | spec/08-05 | spec-reviewer | — | 1 | 5 | 27.3k | 106.3k | 0.0k / 1.1k / 105.2k | $0.10 |
| review | spec/08-06 | spec-reviewer | — | 1 | 4 | 34.4k | 115.4k | 0.0k / 1.9k / 113.5k | $0.14 |
| review | spec/08-07 | spec-reviewer | — | 1 | 5 | 28.4k | 126.7k | 0.0k / 1.4k / 125.3k | $0.11 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 50.7k | 296.7k | 0.0k / 4.5k / 292.2k | $0.25 |

**Per role:** implementer 1.57M ($1.19) · spec-reviewer 773.4k ($0.79) · quality-reviewer 296.7k ($0.25)

**Chain total:** 2.64M tokens · $2.23 (notional on the Max plan) · 15 agent runs ·
active 0h 16m · halted 15h 46m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 08-01/green | implementer | sonnet low | 1 | 1 | success | 17 | 307511 | 43.6k | 0.8 |
| 08-02/green | implementer | sonnet low | 1 | 1 | success | 9 | 128848 | 34.5k | 0.4 |
| 08-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 155797 | 33.3k | 0.4 |
| 08-04/green | implementer | sonnet low | 1 | 1 | success | 10 | 181853 | 32.2k | 0.3 |
| 08-05/green | implementer | sonnet low | 1 | 1 | success | 16 | 176568 | 38.7k | 0.5 |
| 08-06/green | implementer | sonnet low | 1 | 1 | success | 13 | 465515 | 45.3k | 0.7 |
| 08-07/green | implementer | sonnet low | 1 | 1 | success | 7 | 153172 | 32.7k | 0.3 |
| review/spec/08-01 | spec-reviewer | sonnet high | 0 | 1 | success | 17 | 240481 | 35.6k | 0.6 |
| review/spec/08-02 | spec-reviewer | sonnet high | 0 | 1 | success | 3 | 40982 | 21.9k | 0.1 |
| review/spec/08-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 63084 | 23.6k | 0.1 |
| review/spec/08-04 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 80413 | 23.4k | 0.2 |
| review/spec/08-05 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 106288 | 27.3k | 0.2 |
| review/spec/08-06 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 115378 | 34.4k | 0.3 |
| review/spec/08-07 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 126744 | 28.4k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 17 | 296698 | 50.7k | 0.6 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.7 | 0.1 |  |  |
| check | 7 | 0 | 0.3 | 0.1 |  |  |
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
