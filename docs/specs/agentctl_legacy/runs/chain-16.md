---
tags: [chain-run]
topic: agentctl_legacy
chain: "16"
finished: 2026-11-07
cost_usd: 2.64
tokens_m: 3.14
tokens: 3142363
tokens_input: 230
tokens_output: 42518
tokens_cache_read: 2644702
tokens_cache_write: 454913
agent_runs: 20
opus_cost_usd: 0.25
review_cost_usd: 1.25
gate_failures: 3
halts: 1
max_rung: 1
runs: 2
active_minutes: 24.2
halted_minutes: 62.7
slept_minutes: 0.0
gate_minutes: 12.0
deferred_findings: 0
overrides: 0
---
# Chain 16 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 16-01 | green | implementer | 1 | 1 | 9 | 34.4k | 282.2k | 0.0k / 3.6k / 278.6k | $0.17 |
| 16-02 | green | implementer | 1 | 1 | 10 | 35.8k | 307.1k | 0.0k / 4.2k / 302.9k | $0.18 |
| 16-03 | green | implementer | 1 | 1 | 6 | 28.9k | 164.7k | 0.0k / 1.9k / 162.8k | $0.12 |
| 16-04 | green | implementer | 1 | 1 | 9 | 38.3k | 289.4k | 0.0k / 5.4k / 284.0k | $0.20 |
| 16-05 | green | implementer | 1 | 1 | 5 | 27.7k | 133.8k | 0.0k / 1.4k / 132.4k | $0.10 |
| 16-06 | green | implementer | 1 | 1 | 7 | 29.4k | 193.7k | 0.0k / 1.6k / 192.1k | $0.12 |
| 16-07 | green | implementer | 1 | 1 | 8 | 30.7k | 228.4k | 0.0k / 2.5k / 225.9k | $0.14 |
| chain-gate |  | fixer | 1 | 1 | 5 | 26.5k | 125.8k | 0.0k / 1.2k / 124.6k | $0.10 |
| chain-gate |  | fixer | 4 | 1 | 6 | 24.2k | 139.7k | 0.0k / 1.9k / 137.7k | $0.25 |
| review | spec/16-01 | spec-reviewer | — | 1 | 3 | 34.9k | 102.1k | 0.0k / 2.2k / 99.9k | $0.17 |
| review | spec/16-02 | spec-reviewer | — | 1 | 3 | 21.1k | 62.2k | 0.0k / 1.1k / 61.1k | $0.07 |
| review | spec/16-03 | spec-reviewer | — | 1 | 3 | 20.4k | 60.2k | 0.0k / 0.9k / 59.3k | $0.07 |
| review | spec/16-04 | spec-reviewer | — | 1 | 3 | 21.4k | 63.9k | 0.0k / 1.1k / 62.8k | $0.07 |
| review | spec/16-05 | spec-reviewer | — | 1 | 3 | 19.5k | 57.6k | 0.0k / 0.8k / 56.8k | $0.06 |
| review | spec/16-06 | spec-reviewer | — | 1 | 3 | 20.1k | 59.5k | 0.0k / 1.0k / 58.5k | $0.07 |
| review | spec/16-07 | spec-reviewer | — | 1 | 5 | 24.5k | 111.3k | 0.0k / 2.1k / 109.2k | $0.10 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 45.9k | 271.7k | 0.0k / 3.9k / 267.7k | $0.23 |
| review | quality/B2 | quality-reviewer | — | 1 | 5 | 39.2k | 188.1k | 0.0k / 2.1k / 186.0k | $0.17 |
| review | quality/B3 | quality-reviewer | — | 1 | 6 | 37.1k | 219.7k | 0.0k / 2.5k / 217.2k | $0.16 |
| review | quality/B4 | quality-reviewer | — | 1 | 4 | 23.6k | 81.3k | 0.0k / 1.2k / 80.1k | $0.08 |

**Per role:** implementer 1.60M ($1.03) · fixer 265.5k ($0.35) · spec-reviewer 516.8k ($0.61) · quality-reviewer 760.7k ($0.64)

**Chain total:** 3.14M tokens · $2.64 (notional on the Max plan) · 20 agent runs ·
active 0h 24m · halted 1h 2m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 16-01/green | implementer | sonnet low | 1 | 1 | success | 11 | 282249 | 34.4k | 0.6 |
| 16-02/green | implementer | sonnet low | 1 | 1 | success | 17 | 307118 | 35.8k | 0.7 |
| 16-03/green | implementer | sonnet low | 1 | 1 | success | 7 | 164660 | 28.9k | 0.4 |
| 16-04/green | implementer | sonnet low | 1 | 1 | success | 21 | 289415 | 38.3k | 0.7 |
| 16-05/green | implementer | sonnet low | 1 | 1 | success | 6 | 133793 | 27.7k | 0.3 |
| 16-06/green | implementer | sonnet low | 1 | 1 | success | 8 | 193748 | 29.4k | 0.4 |
| 16-07/green | implementer | sonnet low | 1 | 1 | success | 10 | 228418 | 30.7k | 0.5 |
| chain-gate | fixer | sonnet low | 1 | 1 | success | 7 | 125829 | 26.5k | 0.3 |
| chain-gate | fixer | opus medium | 4 | 2 | success | 7 | 139671 | 24.2k | 0.5 |
| review/spec/16-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 102103 | 34.9k | 0.3 |
| review/spec/16-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 62204 | 21.1k | 0.1 |
| review/spec/16-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 60212 | 20.4k | 0.1 |
| review/spec/16-04 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 63873 | 21.4k | 0.1 |
| review/spec/16-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 57610 | 19.5k | 0.1 |
| review/spec/16-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 59516 | 20.1k | 0.1 |
| review/spec/16-07 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 111256 | 24.5k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 271656 | 45.9k | 0.5 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 188091 | 39.2k | 0.3 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 219681 | 37.1k | 0.3 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 81260 | 23.6k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.7 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.2 |  |  |
| check | 7 | 0 | 0.5 | 0.3 |  |  |
| chain-gate | 4 | 3 | 10.1 | 5.9 | 27 | 77 |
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
| gate | chain | chain-gate | 3 | failed: docs |  |
| halt | chain-gate |  | 1 | stuck: the gate failed the same way 3 times |  |
