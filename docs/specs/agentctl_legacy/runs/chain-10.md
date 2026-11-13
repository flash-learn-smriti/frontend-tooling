---
tags: [chain-run]
topic: agentctl_legacy
chain: "10"
finished: 2026-11-06
cost_usd: 2.95
tokens_m: 4.38
tokens: 4378807
tokens_input: 264
tokens_output: 51540
tokens_cache_read: 3814197
tokens_cache_write: 512806
agent_runs: 17
opus_cost_usd: 0.00
review_cost_usd: 1.10
gate_failures: 1
halts: 0
max_rung: 1
runs: 1
active_minutes: 20.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 8.0
deferred_findings: 0
overrides: 0
---
# Chain 10 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 10-01 | green | implementer | 1 | 1 | 11 | 56.3k | 487.3k | 0.0k / 9.7k / 477.6k | $0.33 |
| 10-02 | green | implementer | 1 | 1 | 8 | 35.8k | 265.6k | 0.0k / 2.4k / 263.2k | $0.16 |
| 10-03 | green | implementer | 1 | 1 | 11 | 36.9k | 361.1k | 0.0k / 3.0k / 358.1k | $0.18 |
| 10-04 | green | implementer | 1 | 1 | 17 | 66.9k | 906.9k | 0.0k / 12.0k / 894.9k | $0.44 |
| 10-04 | check | fixer | 1 | 1 | 13 | 36.5k | 413.2k | 0.0k / 3.0k / 410.2k | $0.21 |
| 10-05 | green | implementer | 1 | 1 | 9 | 35.9k | 290.0k | 0.0k / 3.4k / 286.6k | $0.17 |
| 10-06 | green | implementer | 1 | 1 | 4 | 33.7k | 126.1k | 0.0k / 1.3k / 124.8k | $0.13 |
| 10-07 | green | implementer | 1 | 1 | 14 | 41.0k | 498.0k | 0.0k / 4.5k / 493.4k | $0.22 |
| review | spec/10-01 | spec-reviewer | — | 1 | 4 | 35.0k | 129.1k | 0.0k / 1.2k / 127.9k | $0.13 |
| review | spec/10-02 | spec-reviewer | — | 1 | 5 | 25.9k | 120.6k | 0.0k / 1.6k / 119.0k | $0.10 |
| review | spec/10-03 | spec-reviewer | — | 1 | 3 | 23.1k | 63.0k | 0.0k / 0.7k / 62.4k | $0.08 |
| review | spec/10-04 | spec-reviewer | — | 1 | 4 | 44.4k | 148.8k | 0.0k / 1.8k / 147.0k | $0.18 |
| review | spec/10-05 | spec-reviewer | — | 1 | 4 | 31.1k | 104.4k | 0.0k / 1.2k / 103.1k | $0.12 |
| review | spec/10-06 | spec-reviewer | — | 1 | 2 | 20.9k | 40.6k | 0.0k / 0.6k / 40.0k | $0.06 |
| review | spec/10-07 | spec-reviewer | — | 1 | 4 | 28.8k | 101.4k | 0.0k / 1.4k / 99.9k | $0.11 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 47.7k | 240.6k | 0.0k / 2.3k / 238.3k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 3 | 29.2k | 82.0k | 0.0k / 1.4k / 80.6k | $0.11 |

**Per role:** implementer 2.94M ($1.64) · fixer 413.2k ($0.21) · spec-reviewer 707.9k ($0.78) · quality-reviewer 322.6k ($0.31)

**Chain total:** 4.38M tokens · $2.95 (notional on the Max plan) · 17 agent runs ·
active 0h 20m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 10-01/green | implementer | sonnet low | 1 | 1 | success | 38 | 487344 | 56.3k | 1.3 |
| 10-02/green | implementer | sonnet low | 1 | 1 | success | 10 | 265613 | 35.8k | 0.4 |
| 10-03/green | implementer | sonnet low | 1 | 1 | success | 15 | 361129 | 36.9k | 0.6 |
| 10-04/green | implementer | sonnet low | 1 | 1 | success | 48 | 906884 | 66.9k | 1.5 |
| 10-04/check | fixer | sonnet low | 1 | 1 | success | 15 | 413202 | 36.5k | 1.0 |
| 10-05/green | implementer | sonnet low | 1 | 1 | success | 10 | 289975 | 35.9k | 0.6 |
| 10-06/green | implementer | sonnet low | 1 | 1 | success | 6 | 126113 | 33.7k | 0.2 |
| 10-07/green | implementer | sonnet low | 1 | 1 | success | 16 | 497968 | 41.0k | 0.7 |
| review/spec/10-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 129137 | 35.0k | 0.2 |
| review/spec/10-02 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 120566 | 25.9k | 0.3 |
| review/spec/10-03 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 63033 | 23.1k | 0.1 |
| review/spec/10-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 148820 | 44.4k | 0.3 |
| review/spec/10-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 104403 | 31.1k | 0.2 |
| review/spec/10-06 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 40613 | 20.9k | 0.1 |
| review/spec/10-07 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 101363 | 28.8k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 240611 | 47.7k | 0.3 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 82033 | 29.2k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.3 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.2 |  |  |
| check | 8 | 1 | 0.9 | 0.3 |  |  |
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

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 10-04 | check | 1 | 5 selected case(s) failing |  |
