---
tags: [chain-run]
topic: agentctl_legacy
chain: "15"
finished: 2026-11-07
cost_usd: 2.88
tokens_m: 3.38
tokens: 3384379
tokens_input: 246
tokens_output: 50135
tokens_cache_read: 2803654
tokens_cache_write: 530344
agent_runs: 24
opus_cost_usd: 0.00
review_cost_usd: 1.38
gate_failures: 3
halts: 0
max_rung: 1
runs: 1
active_minutes: 27.0
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 14.6
deferred_findings: 0
overrides: 0
---
# Chain 15 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 15-01 | green | implementer | 1 | 1 | 7 | 30.0k | 202.3k | 0.0k / 2.2k / 200.1k | $0.16 |
| 15-02 | green | implementer | 1 | 1 | 9 | 45.5k | 309.1k | 0.0k / 6.9k / 302.2k | $0.25 |
| 15-02 | check | fixer | 1 | 1 | 5 | 29.5k | 143.1k | 0.0k / 1.4k / 141.7k | $0.11 |
| 15-03 | green | implementer | 1 | 1 | 6 | 31.5k | 176.6k | 0.0k / 2.7k / 173.9k | $0.14 |
| 15-04 | green | implementer | 1 | 1 | 6 | 31.3k | 178.2k | 0.0k / 2.1k / 176.1k | $0.13 |
| 15-05 | green | implementer | 1 | 1 | 8 | 42.7k | 275.3k | 0.0k / 6.7k / 268.6k | $0.23 |
| 15-06 | green | implementer | 1 | 1 | 8 | 29.8k | 227.7k | 0.0k / 1.5k / 226.3k | $0.12 |
| 15-07 | green | implementer | 1 | 1 | 10 | 35.3k | 317.4k | 0.0k / 2.3k / 315.1k | $0.16 |
| chain-gate | agentctl | fixer | 1 | 1 | 3 | 25.0k | 69.0k | 0.0k / 0.9k / 68.2k | $0.08 |
| chain-gate |  | fixer | 1 | 1 | 6 | 27.9k | 154.9k | 0.0k / 1.4k / 153.5k | $0.11 |
| review | spec/15-01 | spec-reviewer | — | 1 | 2 | 19.8k | 39.4k | 0.0k / 0.7k / 38.8k | $0.07 |
| review | spec/15-02 | spec-reviewer | — | 1 | 3 | 27.1k | 77.7k | 0.0k / 2.2k / 75.5k | $0.11 |
| review | spec/15-03 | spec-reviewer | — | 1 | 2 | 20.6k | 40.8k | 0.0k / 0.6k / 40.2k | $0.06 |
| review | spec/15-04 | spec-reviewer | — | 1 | 3 | 21.1k | 62.2k | 0.0k / 0.8k / 61.4k | $0.07 |
| review | spec/15-05 | spec-reviewer | — | 1 | 3 | 23.8k | 68.9k | 0.0k / 1.2k / 67.7k | $0.08 |
| review | spec/15-06 | spec-reviewer | — | 1 | 4 | 23.2k | 84.4k | 0.0k / 1.0k / 83.3k | $0.08 |
| review | spec/15-07 | spec-reviewer | — | 1 | 3 | 20.4k | 60.1k | 0.0k / 0.9k / 59.2k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 41.2k | 252.4k | 0.0k / 4.8k / 247.6k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 5 | 38.3k | 175.0k | 0.0k / 2.3k / 172.6k | $0.16 |
| review | quality/B3 | quality-reviewer | — | 1 | 4 | 34.7k | 136.8k | 0.0k / 2.6k / 134.2k | $0.15 |
| review | quality/B4 | quality-reviewer | — | 1 | 5 | 26.8k | 131.1k | 0.0k / 1.8k / 129.2k | $0.11 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 32.4k | 122.2k | 0.0k / 2.0k / 120.2k | $0.13 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 24.4k | 70.3k | 0.0k / 0.7k / 69.7k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.8k | 9.3k | 0.0k / 0.6k / 8.8k | $0.00 |

**Per role:** implementer 1.69M ($1.19) · fixer 437.4k ($0.39) · spec-reviewer 433.6k ($0.54) · quality-reviewer 695.3k ($0.63) · skeptic 122.2k ($0.13) · lesson-scribe 9.3k ($0.00)

**Chain total:** 3.38M tokens · $2.88 (notional on the Max plan) · 24 agent runs ·
active 0h 27m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 15-01/green | implementer | sonnet low | 1 | 1 | success | 8 | 202271 | 30.0k | 0.4 |
| 15-02/green | implementer | sonnet low | 1 | 1 | success | 22 | 309073 | 45.5k | 0.8 |
| 15-02/check | fixer | sonnet low | 1 | 1 | success | 6 | 143148 | 29.5k | 0.4 |
| 15-03/green | implementer | sonnet low | 1 | 1 | success | 7 | 176646 | 31.5k | 0.4 |
| 15-04/green | implementer | sonnet low | 1 | 1 | success | 7 | 178177 | 31.3k | 0.4 |
| 15-05/green | implementer | sonnet low | 1 | 1 | success | 28 | 275314 | 42.7k | 0.7 |
| 15-06/green | implementer | sonnet low | 1 | 1 | success | 9 | 227740 | 29.8k | 0.3 |
| 15-07/green | implementer | sonnet low | 1 | 1 | success | 11 | 317369 | 35.3k | 0.5 |
| chain-gate/agentctl | fixer | sonnet low | 1 | 1 | success | 4 | 69038 | 25.0k | 0.1 |
| chain-gate | fixer | sonnet low | 1 | 1 | success | 8 | 154858 | 27.9k | 0.3 |
| review/spec/15-01 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 39435 | 19.8k | 0.1 |
| review/spec/15-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 77721 | 27.1k | 0.3 |
| review/spec/15-03 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 40798 | 20.6k | 0.1 |
| review/spec/15-04 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 62205 | 21.1k | 0.1 |
| review/spec/15-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 68922 | 23.8k | 0.1 |
| review/spec/15-06 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 84367 | 23.2k | 0.1 |
| review/spec/15-07 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 60132 | 20.4k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 252429 | 41.2k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 174983 | 38.3k | 0.3 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 136841 | 34.7k | 0.3 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 131074 | 26.8k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 122178 | 32.4k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 70347 | 24.4k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9313 | 8.8k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.3 | 0.1 |  |  |
| polish | 7 | 0 | 0.8 | 0.1 |  |  |
| check | 8 | 1 | 0.4 | 0.1 |  |  |
| chain-gate | 4 | 2 | 13.1 | 6.0 | 29 | 75 |
| quick | 2 | 0 | 0.0 | 0.0 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 2 | 1 | 1 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 15-02 | check | 1 | 1 forbid pattern(s) matched |  |
| gate | chain | chain-gate | 2 | failed: test |  |
