---
tags: [chain-run]
topic: agentctl_legacy
chain: "04"
finished: 2026-11-05
cost_usd: 2.87
tokens_m: 3.65
tokens: 3646350
tokens_input: 276
tokens_output: 68341
tokens_cache_read: 3036989
tokens_cache_write: 540744
agent_runs: 23
opus_cost_usd: 0.00
review_cost_usd: 1.61
gate_failures: 1
halts: 1
max_rung: 2
runs: 2
active_minutes: 25.9
halted_minutes: 42.3
slept_minutes: 0.0
gate_minutes: 10.8
deferred_findings: 0
overrides: 0
---
# Chain 04 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 04-01 | green | implementer | 1 | 1 | 4 | 28.9k | 111.2k | 0.0k / 1.5k / 109.7k | $0.11 |
| 04-02 | green | implementer | 1 | 1 | 4 | 28.0k | 107.3k | 0.0k / 1.7k / 105.6k | $0.11 |
| 04-03 | green | implementer | 1 | 1 | 25 | 49.8k | 984.2k | 0.1k / 10.9k / 973.3k | $0.37 |
| 04-04 | red | test-writer | 2 | 1 | 7 | 33.1k | 216.7k | 0.0k / 3.2k / 213.5k | $0.16 |
| 04-04 | green | implementer | 1 | 1 | 4 | 30.6k | 113.6k | 0.0k / 1.4k / 112.2k | $0.11 |
| 04-05 | green | implementer | 1 | 1 | 6 | 30.6k | 168.2k | 0.0k / 1.6k / 166.6k | $0.12 |
| 04-06 | green | implementer | 1 | 1 | 5 | 29.8k | 140.6k | 0.0k / 2.2k / 138.5k | $0.12 |
| 04-07 | green | implementer | 1 | 1 | 4 | 34.8k | 128.6k | 0.0k / 2.5k / 126.1k | $0.14 |
| review | spec/04-01 | spec-reviewer | — | 1 | 4 | 24.7k | 90.7k | 0.0k / 1.8k / 88.9k | $0.12 |
| review | spec/04-02 | spec-reviewer | — | 1 | 7 | 27.6k | 171.9k | 0.0k / 2.8k / 169.0k | $0.13 |
| review | spec/04-03 | spec-reviewer | — | 1 | 4 | 33.6k | 120.0k | 0.0k / 1.9k / 118.0k | $0.14 |
| review | spec/04-04 | spec-reviewer | — | 1 | 3 | 21.3k | 62.3k | 0.0k / 0.8k / 61.5k | $0.07 |
| review | spec/04-05 | spec-reviewer | — | 1 | 5 | 29.1k | 120.5k | 0.0k / 2.4k / 118.1k | $0.12 |
| review | spec/04-06 | spec-reviewer | — | 1 | 4 | 23.0k | 85.8k | 0.0k / 1.5k / 84.3k | $0.09 |
| review | spec/04-07 | spec-reviewer | — | 1 | 4 | 22.8k | 84.2k | 0.0k / 0.8k / 83.4k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 47.9k | 250.9k | 0.0k / 4.7k / 246.2k | $0.24 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 22.3k | 79.1k | 0.0k / 1.1k / 78.1k | $0.08 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 36.9k | 104.6k | 0.0k / 1.4k / 103.1k | $0.17 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 26.1k | 75.0k | 0.0k / 0.9k / 74.1k | $0.10 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 26.2k | 75.0k | 0.0k / 1.1k / 73.9k | $0.09 |
| review | quality/Q3-fix | fixer | 1 | 1 | 10 | 35.2k | 307.2k | 0.0k / 5.1k / 302.1k | $0.19 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.3k | 10.1k | 0.0k / 0.9k / 9.3k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 22.4k | 38.6k | 0.0k / 16.2k / 22.4k | $0.01 |

**Per role:** implementer 1.75M ($1.09) · test-writer 216.7k ($0.16) · spec-reviewer 735.3k ($0.74) · quality-reviewer 330.1k ($0.32) · skeptic 104.6k ($0.17) · fixer 457.2k ($0.38) · lesson-scribe 10.1k ($0.00) · scribe 38.6k ($0.01)

**Chain total:** 3.65M tokens · $2.87 (notional on the Max plan) · 23 agent runs ·
active 0h 25m · halted 0h 42m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 04-01/green | implementer | sonnet low | 1 | 1 | success | 5 | 111236 | 28.9k | 0.3 |
| 04-02/green | implementer | sonnet low | 1 | 1 | success | 6 | 107279 | 28.0k | 0.3 |
| 04-03/green | implementer | sonnet low | 1 | 1 | success | 31 | 984209 | 49.8k | 1.5 |
| 04-04/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 216738 | 33.1k | 0.6 |
| 04-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 113622 | 30.6k | 0.3 |
| 04-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 168215 | 30.6k | 0.5 |
| 04-06/green | implementer | sonnet low | 1 | 1 | success | 7 | 140629 | 29.8k | 0.8 |
| 04-07/green | implementer | sonnet low | 1 | 1 | success | 10 | 128622 | 34.8k | 0.5 |
| review/spec/04-01 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 90736 | 24.7k | 0.4 |
| review/spec/04-02 | spec-reviewer | sonnet high | 0 | 1 | success | 15 | 171906 | 27.6k | 0.4 |
| review/spec/04-03 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 119961 | 33.6k | 0.3 |
| review/spec/04-04 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 62320 | 21.3k | 0.1 |
| review/spec/04-05 | spec-reviewer | sonnet high | 0 | 1 | success | 12 | 120454 | 29.1k | 0.4 |
| review/spec/04-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 85763 | 23.0k | 0.3 |
| review/spec/04-07 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 84152 | 22.8k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 15 | 250931 | 47.9k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 79132 | 22.3k | 0.1 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 104567 | 36.9k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 74956 | 26.1k | 0.3 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 75049 | 26.2k | 0.3 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 12 | 307193 | 35.2k | 0.7 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10120 | 9.3k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 38560 | 22.4k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 0 | 0.5 | 0.1 |  |  |
| polish | 7 | 0 | 0.7 | 0.2 |  |  |
| check | 8 | 1 | 1.0 | 0.3 |  |  |
| red | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 8.5 | 6.1 | 27 | 25 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 3 | 0 | 0.1 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 3 | 0 | 3 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 04-03 | check | 1 | 4 test case(s) lost |  |
| halt | 04-03 check |  | 1 | 4 test case(s) lost |  |
