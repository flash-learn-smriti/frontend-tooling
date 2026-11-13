---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "06"
finished: 2026-10-24
cost_usd: 2.20
tokens_m: 2.87
tokens: 2869543
tokens_input: 174
tokens_output: 61178
tokens_cache_read: 2407311
tokens_cache_write: 400880
agent_runs: 16
opus_cost_usd: 0.00
review_cost_usd: 0.56
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 21.5
halted_minutes: 0.0
slept_minutes: 6.3
gate_minutes: 10.7
deferred_findings: 0
overrides: 0
---
# Chain 06 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 06-01 | red | test-writer | 2 | 1 | 12 | 45.6k | 467.2k | 0.0k / 8.4k / 458.8k | $0.27 |
| 06-02 | red | test-writer | 2 | 1 | 10 | 43.0k | 361.3k | 0.0k / 5.3k / 356.0k | $0.22 |
| 06-03 | red | test-writer | 2 | 2 | 13 | 48.1k | 435.3k | 0.0k / 11.2k / 424.0k | $0.40 |
| 06-04 | red | test-writer | 2 | 1 | 5 | 35.8k | 158.5k | 0.0k / 2.0k / 156.4k | $0.14 |
| 06-04 | green | implementer | 1 | 1 | 4 | 34.3k | 131.7k | 0.0k / 0.9k / 130.8k | $0.16 |
| 06-05 | red | test-writer | 2 | 1 | 5 | 28.2k | 128.0k | 0.0k / 2.0k / 126.0k | $0.11 |
| 06-06 | red | test-writer | 2 | 2 | 17 | 42.0k | 543.9k | 0.0k / 7.1k / 536.8k | $0.33 |
| review | spec/06-04 | spec-reviewer | — | 1 | 2 | 22.7k | 41.9k | 0.0k / 0.9k / 40.9k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 9 | 37.7k | 317.3k | 0.0k / 3.4k / 313.9k | $0.19 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 30.3k | 87.3k | 0.0k / 1.2k / 86.1k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 26.3k | 75.6k | 0.0k / 0.9k / 74.7k | $0.09 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 25.6k | 74.2k | 0.0k / 0.6k / 73.6k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.8k | 9.5k | 0.0k / 0.7k / 8.8k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 21.4k | 37.9k | 0.0k / 16.5k / 21.4k | $0.01 |

**Per role:** test-writer 2.09M ($1.48) · implementer 131.7k ($0.16) · spec-reviewer 41.9k ($0.08) · quality-reviewer 317.3k ($0.19) · skeptic 87.3k ($0.11) · fixer 149.8k ($0.17) · lesson-scribe 9.5k ($0.00) · scribe 37.9k ($0.01)

**Chain total:** 2.87M tokens · $2.20 (notional on the Max plan) · 16 agent runs ·
active 0h 21m · halted 0h 0m · slept on usage limits 0h 6m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 06-01/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 467174 | 45.6k | 1.0 |
| 06-02/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 361339 | 43.0k | 0.7 |
| 06-03/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 55871 | 31.3k | 0.1 |
| 06-03/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 379397 | 48.1k | 1.1 |
| 06-04/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 158454 | 35.8k | 0.3 |
| 06-04/green | implementer | sonnet low | 1 | 1 | success | 6 | 131745 | 34.3k | 0.3 |
| 06-05/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 128022 | 28.2k | 0.3 |
| 06-06/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 441429 | 42.0k | 0.8 |
| 06-06/red | test-writer | sonnet medium | 2 | 2 | success | 5 | 102436 | 26.8k | 0.2 |
| review/spec/06-04 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 41867 | 22.7k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 317341 | 37.7k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 87294 | 30.3k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 75592 | 26.3k | 0.2 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 4 | 74217 | 25.6k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9468 | 8.8k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 37897 | 21.4k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 7 | 1 | 0.0 | 0.0 |  |  |
| polish | 6 | 0 | 0.5 | 0.1 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| green | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 10.1 | 6.7 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 2 | 0 | 0.1 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 2 | 0 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 06-06 | red | 1 | 1 planned case(s) not found |  |
