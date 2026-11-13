---
tags: [chain-run]
topic: agentctl_commands
chain: "09"
finished: 2026-10-21
cost_usd: 2.19
tokens_m: 2.36
tokens: 2361608
tokens_input: 166
tokens_output: 66586
tokens_cache_read: 1846963
tokens_cache_write: 447893
agent_runs: 22
opus_cost_usd: 0.00
review_cost_usd: 0.98
gate_failures: 2
halts: 0
max_rung: 2
runs: 1
active_minutes: 27.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 10.4
deferred_findings: 1
overrides: 0
---
# Chain 09 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 09-01 | red | test-writer | 2 | 1 | 14 | 44.0k | 524.1k | 0.0k / 7.4k / 516.7k | $0.26 |
| 09-01 | green | implementer | 1 | 1 | 4 | 32.9k | 125.2k | 0.0k / 1.3k / 123.9k | $0.12 |
| 09-02 | green | implementer | 1 | 1 | 3 | 27.2k | 78.5k | 0.0k / 1.1k / 77.4k | $0.09 |
| 09-03 | green | implementer | 1 | 1 | 5 | 31.5k | 145.0k | 0.0k / 1.6k / 143.4k | $0.12 |
| 09-04 | green | implementer | 1 | 1 | 8 | 33.4k | 249.0k | 0.0k / 2.1k / 246.9k | $0.15 |
| 09-05 | red | test-writer | 2 | 1 | 5 | 29.0k | 128.1k | 0.0k / 2.8k / 125.3k | $0.12 |
| 09-06 | green | implementer | 1 | 1 | 5 | 39.2k | 167.1k | 0.0k / 5.9k / 161.2k | $0.20 |
| 09-07 | green | implementer | 1 | 1 | 4 | 30.1k | 113.7k | 0.0k / 1.4k / 112.3k | $0.11 |
| review | spec/09-01 | spec-reviewer | — | 1 | 3 | 22.8k | 65.2k | 0.0k / 0.7k / 64.4k | $0.08 |
| review | spec/09-02 | spec-reviewer | — | 1 | 3 | 24.2k | 61.8k | 0.0k / 0.9k / 60.9k | $0.08 |
| review | spec/09-03 | spec-reviewer | — | 1 | 2 | 21.9k | 40.8k | 0.0k / 0.4k / 40.4k | $0.07 |
| review | spec/09-04 | spec-reviewer | — | 1 | 3 | 22.4k | 60.9k | 0.0k / 0.6k / 60.3k | $0.07 |
| review | spec/09-06 | spec-reviewer | — | 1 | 3 | 23.8k | 65.3k | 0.0k / 0.9k / 64.4k | $0.08 |
| review | spec/09-07 | spec-reviewer | — | 1 | 5 | 22.2k | 102.9k | 0.0k / 1.2k / 101.6k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 37.5k | 100.1k | 0.0k / 2.7k / 97.4k | $0.16 |
| review | quality/B1-skeptic | skeptic | — | 1 | 1 | 28.1k | 28.8k | 0.0k / 0.7k / 28.1k | $0.09 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 30.4k | 110.0k | 0.0k / 1.6k / 108.3k | $0.12 |
| review | quality/Q2-fix | fixer | 1 | 1 | 4 | 22.8k | 90.5k | 0.0k / 1.0k / 89.5k | $0.08 |
| review | quality/Q2-fix | fixer | 2 | 1 | 1 | 23.2k | 23.9k | 0.0k / 0.7k / 23.2k | $0.07 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.8k | 9.5k | 0.0k / 0.7k / 8.8k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 20.6k | 71.4k | 0.0k / 31.1k / 40.3k | $0.02 |

**Per role:** test-writer 652.2k ($0.38) · implementer 878.6k ($0.80) · spec-reviewer 396.8k ($0.46) · quality-reviewer 100.1k ($0.16) · skeptic 28.8k ($0.09) · fixer 224.3k ($0.27) · lesson-scribe 9.5k ($0.00) · scribe 71.4k ($0.02)

**Chain total:** 2.36M tokens · $2.19 (notional on the Max plan) · 22 agent runs ·
active 0h 27m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 09-01/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 524108 | 44.0k | 4.6 |
| 09-01/green | implementer | sonnet low | 1 | 1 | success | 6 | 125199 | 32.9k | 0.4 |
| 09-02/green | implementer | sonnet low | 1 | 1 | success | 4 | 78505 | 27.2k | 0.4 |
| 09-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 144996 | 31.5k | 0.4 |
| 09-04/green | implementer | sonnet low | 1 | 1 | success | 9 | 249021 | 33.4k | 0.8 |
| 09-05/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 128091 | 29.0k | 1.0 |
| 09-06/green | implementer | sonnet low | 1 | 1 | success | 12 | 167136 | 39.2k | 0.6 |
| 09-07/green | implementer | sonnet low | 1 | 1 | success | 8 | 113731 | 30.1k | 0.3 |
| review/spec/09-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 65166 | 22.8k | 0.1 |
| review/spec/09-02 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 61808 | 24.2k | 0.2 |
| review/spec/09-03 | spec-reviewer | sonnet high | 0 | 1 | success | 3 | 40787 | 21.9k | 0.1 |
| review/spec/09-04 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 60870 | 22.4k | 0.4 |
| review/spec/09-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 65273 | 23.8k | 0.1 |
| review/spec/09-07 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 102865 | 22.2k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 100089 | 37.5k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 2 | 28821 | 28.1k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 8 | 109950 | 30.4k | 0.3 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 90458 | 22.8k | 0.3 |
| review/quality/Q2-fix | fixer | sonnet medium | 2 | 2 | success | 2 | 23897 | 23.2k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9452 | 8.8k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 34395 | 19.7k | 0.8 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 36990 | 20.6k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 2 | 0 | 0.0 | 0.0 |  |  |
| green | 6 | 0 | 0.6 | 0.2 |  |  |
| polish | 7 | 0 | 0.5 | 0.1 |  |  |
| check | 7 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.2 | 6.3 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 3 | 2 | 0.1 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 2 | 0 | 1 | 1 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | review/quality/Q2-fix | quick | 2 | tests removed or weakened |  |
