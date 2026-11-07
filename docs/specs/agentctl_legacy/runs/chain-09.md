---
tags: [chain-run]
topic: agentctl_legacy
chain: "09"
finished: 2026-11-06
cost_usd: 2.46
tokens_m: 3.58
tokens: 3577564
tokens_input: 242
tokens_output: 45827
tokens_cache_read: 3107908
tokens_cache_write: 423587
agent_runs: 16
opus_cost_usd: 0.00
review_cost_usd: 1.05
gate_failures: 0
halts: 0
max_rung: 1
runs: 1
active_minutes: 19.0
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 7.9
deferred_findings: 0
overrides: 0
---
# Chain 09 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 09-01 | green | implementer | 1 | 1 | 8 | 35.7k | 256.6k | 0.0k / 2.4k / 254.1k | $0.16 |
| 09-02 | green | implementer | 1 | 1 | 5 | 33.6k | 157.4k | 0.0k / 2.1k / 155.3k | $0.14 |
| 09-03 | green | implementer | 1 | 1 | 8 | 33.9k | 248.2k | 0.0k / 2.9k / 245.3k | $0.16 |
| 09-04 | green | implementer | 1 | 1 | 12 | 39.3k | 404.3k | 0.0k / 5.0k / 399.2k | $0.21 |
| 09-05 | green | implementer | 1 | 1 | 11 | 39.9k | 375.9k | 0.0k / 5.2k / 370.6k | $0.22 |
| 09-06 | green | implementer | 1 | 1 | 20 | 58.2k | 792.1k | 0.0k / 10.5k / 781.6k | $0.38 |
| 09-07 | green | implementer | 1 | 1 | 6 | 35.9k | 185.3k | 0.0k / 2.9k / 182.4k | $0.16 |
| review | spec/09-01 | spec-reviewer | — | 1 | 4 | 28.7k | 96.3k | 0.0k / 1.4k / 94.8k | $0.11 |
| review | spec/09-02 | spec-reviewer | — | 1 | 3 | 23.6k | 63.7k | 0.0k / 0.8k / 62.8k | $0.08 |
| review | spec/09-03 | spec-reviewer | — | 1 | 8 | 29.4k | 203.4k | 0.0k / 3.0k / 200.4k | $0.14 |
| review | spec/09-04 | spec-reviewer | — | 1 | 4 | 28.6k | 96.9k | 0.0k / 1.1k / 95.8k | $0.11 |
| review | spec/09-05 | spec-reviewer | — | 1 | 3 | 24.6k | 66.9k | 0.0k / 1.1k / 65.8k | $0.09 |
| review | spec/09-06 | spec-reviewer | — | 1 | 3 | 31.7k | 88.2k | 0.0k / 1.2k / 87.0k | $0.12 |
| review | spec/09-07 | spec-reviewer | — | 1 | 3 | 23.3k | 65.0k | 0.0k / 0.8k / 64.2k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 9 | 48.1k | 388.2k | 0.0k / 4.3k / 383.8k | $0.24 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 25.2k | 89.4k | 0.0k / 1.1k / 88.3k | $0.09 |

**Per role:** implementer 2.42M ($1.42) · spec-reviewer 680.3k ($0.71) · quality-reviewer 477.5k ($0.33)

**Chain total:** 3.58M tokens · $2.46 (notional on the Max plan) · 16 agent runs ·
active 0h 18m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 09-01/green | implementer | sonnet low | 1 | 1 | success | 10 | 256568 | 35.7k | 0.4 |
| 09-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 157378 | 33.6k | 0.3 |
| 09-03/green | implementer | sonnet low | 1 | 1 | success | 10 | 248194 | 33.9k | 0.5 |
| 09-04/green | implementer | sonnet low | 1 | 1 | success | 17 | 404312 | 39.3k | 0.6 |
| 09-05/green | implementer | sonnet low | 1 | 1 | success | 24 | 375907 | 39.9k | 0.8 |
| 09-06/green | implementer | sonnet low | 1 | 1 | success | 47 | 792091 | 58.2k | 1.4 |
| 09-07/green | implementer | sonnet low | 1 | 1 | success | 13 | 185320 | 35.9k | 0.5 |
| review/spec/09-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 96256 | 28.7k | 0.3 |
| review/spec/09-02 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 63651 | 23.6k | 0.1 |
| review/spec/09-03 | spec-reviewer | sonnet high | 0 | 1 | success | 15 | 203389 | 29.4k | 0.4 |
| review/spec/09-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 96871 | 28.6k | 0.2 |
| review/spec/09-05 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 66898 | 24.6k | 0.1 |
| review/spec/09-06 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 88177 | 31.7k | 0.3 |
| review/spec/09-07 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 65013 | 23.3k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 17 | 388182 | 48.1k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 89357 | 25.2k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.6 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.2 |  |  |
| check | 7 | 0 | 0.5 | 0.3 |  |  |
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
