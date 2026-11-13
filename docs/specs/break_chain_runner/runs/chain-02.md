---
tags: [chain-run]
topic: break_chain_runner
chain: "02"
finished: 2026-10-17
cost_usd: 4.04
tokens_m: 7.31
tokens: 7309712
tokens_input: 382
tokens_output: 81817
tokens_cache_read: 6499524
tokens_cache_write: 727989
agent_runs: 20
opus_cost_usd: 0.00
review_cost_usd: 2.16
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 39.1
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 22.7
deferred_findings: 0
overrides: 0
---
# Chain 02 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 02-01 | green | implementer | 1 | 1 | 23 | 61.8k | 1.02M | 0.0k / 0.2k / 1.02M | $0.00 |
| 02-02 | green | implementer | 1 | 1 | 16 | 57.6k | 704.2k | 0.0k / 11.6k / 692.6k | $0.38 |
| 02-03 | green | implementer | 1 | 1 | 9 | 36.5k | 297.1k | 0.0k / 3.7k / 293.4k | $0.18 |
| 02-04 | green | implementer | 1 | 1 | 19 | 51.6k | 764.1k | 0.0k / 7.7k / 756.4k | $0.32 |
| 02-05 | green | implementer | 1 | 1 | 15 | 51.8k | 615.5k | 0.0k / 8.5k / 607.0k | $0.32 |
| 02-06 | green | implementer | 1 | 1 | 19 | 51.2k | 789.9k | 0.0k / 11.3k / 778.6k | $0.36 |
| 02-06 | green | implementer | 2 | 1 | 13 | 50.9k | 565.6k | 0.0k / 8.6k / 556.9k | $0.31 |
| review | spec/02-01 | spec-reviewer | — | 1 | 4 | 40.4k | 141.3k | 0.0k / 1.6k / 139.7k | $0.17 |
| review | spec/02-02 | spec-reviewer | — | 1 | 4 | 32.9k | 119.6k | 0.0k / 1.5k / 118.1k | $0.13 |
| review | spec/02-03 | spec-reviewer | — | 1 | 7 | 28.1k | 168.3k | 0.0k / 2.7k / 165.6k | $0.13 |
| review | spec/02-04 | spec-reviewer | — | 1 | 4 | 37.0k | 140.0k | 0.0k / 1.7k / 138.2k | $0.15 |
| review | spec/02-05 | spec-reviewer | — | 1 | 5 | 32.5k | 137.4k | 0.0k / 1.6k / 135.8k | $0.13 |
| review | spec/02-06 | spec-reviewer | — | 1 | 6 | 43.5k | 236.2k | 0.0k / 2.4k / 233.8k | $0.19 |
| review | quality/B1 | quality-reviewer | — | 1 | 11 | 43.2k | 388.9k | 0.0k / 4.2k / 384.7k | $0.22 |
| review | quality/B2 | quality-reviewer | — | 1 | 7 | 63.3k | 339.3k | 0.0k / 4.4k / 334.9k | $0.30 |
| review | quality/B3 | quality-reviewer | — | 1 | 7 | 41.8k | 236.6k | 0.0k / 2.5k / 234.1k | $0.18 |
| review | quality/B4 | quality-reviewer | — | 1 | 7 | 27.9k | 165.1k | 0.0k / 2.9k / 162.1k | $0.13 |
| review | quality/B5 | quality-reviewer | — | 1 | 9 | 40.7k | 326.9k | 0.0k / 3.1k / 323.7k | $0.20 |
| review | quality/B2-skeptic | skeptic | — | 1 | 2 | 39.2k | 73.6k | 0.0k / 0.6k / 73.0k | $0.17 |
| review | quality/B4-skeptic | skeptic | — | 1 | 4 | 20.5k | 75.5k | 0.0k / 1.1k / 74.4k | $0.07 |

**Per role:** implementer 4.76M ($1.87) · spec-reviewer 942.8k ($0.89) · quality-reviewer 1.46M ($1.03) · skeptic 149.2k ($0.24)

**Chain total:** 7.31M tokens · $4.04 (notional on the Max plan) · 20 agent runs ·
active 0h 39m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 02-01/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 23 | 1024600 | 61.8k | 0.0 |
| 02-02/green | implementer | sonnet low | 1 | 1 | success | 25 | 704234 | 57.6k | 1.3 |
| 02-03/green | implementer | sonnet low | 1 | 1 | success | 15 | 297080 | 36.5k | 0.7 |
| 02-04/green | implementer | sonnet low | 1 | 1 | success | 22 | 764089 | 51.6k | 1.2 |
| 02-05/green | implementer | sonnet low | 1 | 1 | success | 25 | 615498 | 51.8k | 1.1 |
| 02-06/green | implementer | sonnet low | 1 | 1 | success | 23 | 789890 | 51.2k | 1.4 |
| 02-06/green | implementer | sonnet medium | 2 | 2 | success | 17 | 565568 | 50.9k | 1.2 |
| review/spec/02-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 141336 | 40.4k | 0.2 |
| review/spec/02-02 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 119585 | 32.9k | 0.2 |
| review/spec/02-03 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 168337 | 28.1k | 0.4 |
| review/spec/02-04 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 139959 | 37.0k | 0.3 |
| review/spec/02-05 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 137407 | 32.5k | 0.2 |
| review/spec/02-06 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 236165 | 43.5k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 18 | 388873 | 43.2k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 17 | 339306 | 63.3k | 0.6 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 236629 | 41.8k | 0.4 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 165084 | 27.9k | 0.4 |
| review/quality/B5 | quality-reviewer | sonnet high | 0 | 1 | success | 16 | 326882 | 40.7k | 0.5 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 73645 | 39.2k | 0.1 |
| review/quality/B4-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 75545 | 20.5k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 1 | 0.4 | 0.1 |  |  |
| polish | 6 | 0 | 6.9 | 1.5 |  |  |
| check | 6 | 0 | 9.1 | 1.6 |  |  |
| chain-gate | 1 | 0 | 6.3 | 6.3 | 24 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 2 | 2 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 02-06 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/gates/gate_runner_test.dart |  |
