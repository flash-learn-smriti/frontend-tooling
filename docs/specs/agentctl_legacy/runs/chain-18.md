---
tags: [chain-run]
topic: agentctl_legacy
chain: "18"
finished: 2026-11-07
cost_usd: 2.69
tokens_m: 3.42
tokens: 3423266
tokens_input: 230
tokens_output: 50248
tokens_cache_read: 2898455
tokens_cache_write: 474333
agent_runs: 19
opus_cost_usd: 0.00
review_cost_usd: 1.24
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 18.4
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 7.5
deferred_findings: 0
overrides: 0
---
# Chain 18 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 18-01 | green | implementer | 1 | 1 | 7 | 40.7k | 228.4k | 0.0k / 5.7k / 222.7k | $0.24 |
| 18-02 | green | implementer | 1 | 1 | 6 | 30.2k | 171.7k | 0.0k / 2.1k / 169.7k | $0.13 |
| 18-03 | green | implementer | 1 | 1 | 8 | 33.9k | 237.3k | 0.0k / 3.4k / 233.9k | $0.16 |
| 18-04 | green | implementer | 1 | 1 | 10 | 33.5k | 299.1k | 0.0k / 2.9k / 296.2k | $0.16 |
| 18-05 | green | implementer | 1 | 1 | 3 | 27.1k | 80.7k | 0.0k / 1.4k / 79.3k | $0.10 |
| 18-05 | green | implementer | 2 | 1 | 13 | 49.3k | 525.5k | 0.0k / 7.8k / 517.7k | $0.29 |
| 18-06 | green | implementer | 1 | 1 | 8 | 42.1k | 280.5k | 0.0k / 6.7k / 273.8k | $0.23 |
| 18-07 | green | implementer | 1 | 1 | 10 | 31.8k | 291.3k | 0.0k / 2.3k / 289.0k | $0.15 |
| review | spec/18-01 | spec-reviewer | — | 1 | 2 | 23.2k | 46.0k | 0.0k / 0.8k / 45.2k | $0.10 |
| review | spec/18-02 | spec-reviewer | — | 1 | 2 | 20.4k | 40.6k | 0.0k / 0.7k / 39.9k | $0.06 |
| review | spec/18-03 | spec-reviewer | — | 1 | 4 | 21.2k | 83.6k | 0.0k / 1.1k / 82.5k | $0.08 |
| review | spec/18-04 | spec-reviewer | — | 1 | 4 | 26.0k | 94.5k | 0.0k / 1.7k / 92.8k | $0.10 |
| review | spec/18-05 | spec-reviewer | — | 1 | 3 | 23.9k | 70.9k | 0.0k / 1.3k / 69.6k | $0.09 |
| review | spec/18-06 | spec-reviewer | — | 1 | 3 | 22.8k | 67.6k | 0.0k / 1.2k / 66.4k | $0.08 |
| review | spec/18-07 | spec-reviewer | — | 1 | 3 | 20.8k | 60.7k | 0.0k / 0.8k / 59.9k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 10 | 39.3k | 367.8k | 0.0k / 4.3k / 363.5k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 5 | 38.0k | 180.4k | 0.0k / 1.6k / 178.7k | $0.16 |
| review | quality/B3 | quality-reviewer | — | 1 | 5 | 35.8k | 159.7k | 0.0k / 2.2k / 157.5k | $0.15 |
| review | quality/B4 | quality-reviewer | — | 1 | 4 | 35.5k | 136.8k | 0.0k / 2.1k / 134.6k | $0.15 |

**Per role:** implementer 2.11M ($1.45) · spec-reviewer 464.1k ($0.58) · quality-reviewer 844.6k ($0.67)

**Chain total:** 3.42M tokens · $2.69 (notional on the Max plan) · 19 agent runs ·
active 0h 18m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 18-01/green | implementer | sonnet low | 1 | 1 | success | 25 | 228393 | 40.7k | 0.6 |
| 18-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 171740 | 30.2k | 0.3 |
| 18-03/green | implementer | sonnet low | 1 | 1 | success | 12 | 237295 | 33.9k | 0.5 |
| 18-04/green | implementer | sonnet low | 1 | 1 | success | 11 | 299094 | 33.5k | 0.6 |
| 18-05/green | implementer | sonnet low | 1 | 1 | success | 4 | 80716 | 27.1k | 0.2 |
| 18-05/green | implementer | sonnet medium | 2 | 2 | success | 37 | 525454 | 49.3k | 1.0 |
| 18-06/green | implementer | sonnet low | 1 | 1 | success | 28 | 280546 | 42.1k | 0.8 |
| 18-07/green | implementer | sonnet low | 1 | 1 | success | 11 | 291330 | 31.8k | 0.5 |
| review/spec/18-01 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 46008 | 23.2k | 0.1 |
| review/spec/18-02 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 40646 | 20.4k | 0.1 |
| review/spec/18-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 83643 | 21.2k | 0.1 |
| review/spec/18-04 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 94526 | 26.0k | 0.2 |
| review/spec/18-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 70877 | 23.9k | 0.2 |
| review/spec/18-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 67636 | 22.8k | 0.2 |
| review/spec/18-07 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 60714 | 20.8k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 16 | 367847 | 39.3k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 180370 | 38.0k | 0.2 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 159667 | 35.8k | 0.3 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 136764 | 35.5k | 0.3 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 8 | 1 | 0.4 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.1 |  |  |
| check | 7 | 0 | 0.3 | 0.1 |  |  |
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

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 18-05 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/feature/domain/tracking_test.dart test/import_order_test.dart |  |
