---
tags: [chain-run]
topic: break_chain_runner
chain: "06"
finished: 2026-10-18
cost_usd: 2.04
tokens_m: 4.80
tokens: 4803182
tokens_input: 252
tokens_output: 32481
tokens_cache_read: 4292726
tokens_cache_write: 477723
agent_runs: 15
opus_cost_usd: 0.00
review_cost_usd: 1.47
gate_failures: 1
halts: 0
max_rung: 1
runs: 1
active_minutes: 20.0
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 9.4
deferred_findings: 0
overrides: 0
---
# Chain 06 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 06-01 | green | implementer | 1 | 2 | 29 | 62.3k | 1.26M | 0.1k / 2.6k / 1.26M | $0.17 |
| 06-02 | green | implementer | 1 | 1 | 23 | 58.8k | 1.05M | 0.0k / 0.3k / 1.05M | $0.00 |
| 06-03 | green | implementer | 1 | 1 | 15 | 54.1k | 676.5k | 0.0k / 6.1k / 670.4k | $0.31 |
| 06-04 | green | implementer | 1 | 1 | 4 | 25.0k | 96.8k | 0.0k / 1.1k / 95.6k | $0.09 |
| review | spec/06-01 | spec-reviewer | — | 1 | 4 | 42.3k | 161.4k | 0.0k / 2.0k / 159.3k | $0.18 |
| review | spec/06-02 | spec-reviewer | — | 1 | 5 | 33.9k | 162.6k | 0.0k / 1.7k / 160.9k | $0.14 |
| review | spec/06-03 | spec-reviewer | — | 1 | 7 | 38.6k | 209.0k | 0.0k / 2.8k / 206.1k | $0.17 |
| review | spec/06-04 | spec-reviewer | — | 1 | 4 | 19.6k | 74.2k | 0.0k / 1.1k / 73.0k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 9 | 38.6k | 305.0k | 0.0k / 5.3k / 299.7k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 7 | 38.1k | 233.2k | 0.0k / 3.0k / 230.2k | $0.17 |
| review | quality/B3 | quality-reviewer | — | 1 | 5 | 30.6k | 134.8k | 0.0k / 1.8k / 133.0k | $0.12 |
| review | quality/B4 | quality-reviewer | — | 1 | 5 | 30.6k | 149.0k | 0.0k / 1.9k / 147.1k | $0.13 |
| review | quality/B5 | quality-reviewer | — | 1 | 4 | 42.3k | 153.1k | 0.0k / 1.2k / 151.9k | $0.17 |
| review | quality/B2-skeptic | skeptic | — | 1 | 5 | 29.4k | 138.7k | 0.0k / 1.6k / 137.1k | $0.12 |

**Per role:** implementer 3.08M ($0.56) · spec-reviewer 607.1k ($0.56) · quality-reviewer 975.1k ($0.80) · skeptic 138.7k ($0.12)

**Chain total:** 4.80M tokens · $2.04 (notional on the Max plan) · 15 agent runs ·
active 0h 20m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 06-01/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 23 | 1047100 | 62.3k | 0.0 |
| 06-01/green | implementer | sonnet low | 1 | 2 | success | 7 | 214834 | 38.7k | 0.7 |
| 06-02/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 23 | 1047104 | 58.8k | 0.0 |
| 06-03/green | implementer | sonnet low | 1 | 1 | success | 17 | 676503 | 54.1k | 1.1 |
| 06-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 96786 | 25.0k | 0.2 |
| review/spec/06-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 161356 | 42.3k | 0.3 |
| review/spec/06-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 162590 | 33.9k | 0.2 |
| review/spec/06-03 | spec-reviewer | sonnet high | 0 | 1 | success | 13 | 208965 | 38.6k | 0.4 |
| review/spec/06-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 74171 | 19.6k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 18 | 304961 | 38.6k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 233195 | 38.1k | 0.4 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 134838 | 30.6k | 0.3 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 148969 | 30.6k | 0.3 |
| review/quality/B5 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 153135 | 42.3k | 0.2 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 138675 | 29.4k | 0.2 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 5 | 1 | 0.4 | 0.2 |  |  |
| polish | 4 | 0 | 0.9 | 0.3 |  |  |
| check | 4 | 0 | 2.0 | 0.6 |  |  |
| chain-gate | 1 | 0 | 6.2 | 6.2 | 25 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 1 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 06-01 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/run/halt_reporter_test.dart |  |
