---
tags: [chain-run]
topic: break_chain_runner
chain: "01"
finished: 2026-10-17
cost_usd: 0.85
tokens_m: 1.12
tokens: 1117973
tokens_input: 60
tokens_output: 16991
tokens_cache_read: 954641
tokens_cache_write: 146281
agent_runs: 4
opus_cost_usd: 0.00
review_cost_usd: 0.85
gate_failures: 0
halts: 0
max_rung: 0
runs: 1
active_minutes: 11.8
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 9.0
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| review | quality/B1 | quality-reviewer | — | 1 | 8 | 46.2k | 290.7k | 0.0k / 5.3k / 285.4k | $0.26 |
| review | quality/B2 | quality-reviewer | — | 1 | 11 | 63.1k | 524.0k | 0.0k / 8.1k / 515.9k | $0.35 |
| review | quality/B3 | quality-reviewer | — | 1 | 6 | 33.7k | 192.8k | 0.0k / 2.1k / 190.7k | $0.15 |
| review | quality/B4 | quality-reviewer | — | 1 | 5 | 23.7k | 110.4k | 0.0k / 1.5k / 108.9k | $0.09 |

**Per role:** quality-reviewer 1.12M ($0.85)

**Chain total:** 1.12M tokens · $0.85 (notional on the Max plan) · 4 agent runs ·
active 0h 11m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 19 | 290706 | 46.2k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 24 | 524017 | 63.1k | 1.1 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 192801 | 33.7k | 0.3 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 110449 | 23.7k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 9.0 | 9.0 | 24 | 0 |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| quality | 0 | 0 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
