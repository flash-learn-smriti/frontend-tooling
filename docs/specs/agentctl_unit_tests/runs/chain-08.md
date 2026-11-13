---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "08"
finished: 2026-10-24
cost_usd: 2.10
tokens_m: 3.14
tokens: 3135126
tokens_input: 162
tokens_output: 63897
tokens_cache_read: 2775408
tokens_cache_write: 295659
agent_runs: 8
opus_cost_usd: 0.00
review_cost_usd: 0.37
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 18.4
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 8.2
deferred_findings: 0
overrides: 0
---
# Chain 08 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 08-01 | red | test-writer | 2 | 1 | 15 | 48.9k | 583.4k | 0.0k / 11.6k / 571.8k | $0.33 |
| 08-02 | red | test-writer | 2 | 1 | 10 | 47.5k | 357.7k | 0.0k / 9.4k / 348.3k | $0.28 |
| 08-03 | red | test-writer | 2 | 1 | 14 | 54.9k | 641.5k | 0.0k / 12.8k / 628.7k | $0.37 |
| 08-04 | red | test-writer | 2 | 1 | 14 | 52.5k | 582.3k | 0.0k / 13.2k / 569.0k | $0.36 |
| 08-05 | red | test-writer | 2 | 1 | 10 | 51.1k | 375.6k | 0.0k / 9.1k / 366.5k | $0.29 |
| chain-gate | flash_card | fixer | 1 | 1 | 4 | 25.8k | 97.8k | 0.0k / 0.9k / 96.9k | $0.09 |
| review | quality/B1 | quality-reviewer | — | 1 | 10 | 46.7k | 393.5k | 0.0k / 4.8k / 388.7k | $0.24 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 31.3k | 103.4k | 0.0k / 2.2k / 101.2k | $0.13 |

**Per role:** test-writer 2.54M ($1.64) · fixer 97.8k ($0.09) · quality-reviewer 496.9k ($0.37)

**Chain total:** 3.14M tokens · $2.10 (notional on the Max plan) · 8 agent runs ·
active 0h 18m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 08-01/red | test-writer | sonnet medium | 2 | 1 | success | 18 | 583389 | 48.9k | 1.2 |
| 08-02/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 357740 | 47.5k | 1.1 |
| 08-03/red | test-writer | sonnet medium | 2 | 1 | success | 21 | 641489 | 54.9k | 1.4 |
| 08-04/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 582251 | 52.5k | 1.4 |
| 08-05/red | test-writer | sonnet medium | 2 | 1 | success | 13 | 375607 | 51.1k | 1.0 |
| chain-gate/flash_card | fixer | sonnet low | 1 | 1 | success | 6 | 97768 | 25.8k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 393477 | 46.7k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 103405 | 31.3k | 0.3 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| polish | 5 | 0 | 0.5 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 1 | 7.7 | 6.7 | 26 | 24 |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 0 | 0 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | chain | chain-gate | 1 | failed: test |  |
