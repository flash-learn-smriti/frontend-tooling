---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "10"
finished: 2026-10-24
cost_usd: 2.01
tokens_m: 2.96
tokens: 2960917
tokens_input: 158
tokens_output: 94025
tokens_cache_read: 2529516
tokens_cache_write: 337218
agent_runs: 12
opus_cost_usd: 0.00
review_cost_usd: 0.59
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 22.7
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 10.4
deferred_findings: 0
overrides: 0
---
# Chain 10 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 10-01 | red | test-writer | 2 | 1 | 13 | 63.2k | 604.0k | 0.0k / 14.8k / 589.2k | $0.42 |
| 10-02 | red | test-writer | 2 | 1 | 11 | 50.0k | 429.2k | 0.0k / 9.6k / 419.6k | $0.30 |
| 10-03 | red | test-writer | 2 | 1 | 11 | 44.1k | 396.5k | 0.0k / 9.7k / 386.8k | $0.27 |
| 10-03 | check | fixer | 1 | 1 | 3 | 28.2k | 84.0k | 0.0k / 0.7k / 83.3k | $0.10 |
| 10-04 | red | test-writer | 2 | 1 | 14 | 46.1k | 519.7k | 0.0k / 10.6k / 509.0k | $0.30 |
| review | quality/B1 | quality-reviewer | — | 1 | 8 | 45.2k | 306.5k | 0.0k / 4.8k / 301.7k | $0.23 |
| review | quality/B1-skeptic | skeptic | — | 1 | 2 | 30.5k | 60.9k | 0.0k / 1.0k / 59.9k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 13 | 42.8k | 462.0k | 0.0k / 6.5k / 455.5k | $0.25 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.9k | 9.5k | 0.0k / 0.7k / 8.9k | $0.00 |
| wrapup | lessons-merge | scribe | — | 3 | 3 | 21.4k | 88.5k | 0.0k / 35.5k / 53.0k | $0.03 |

**Per role:** test-writer 1.95M ($1.30) · fixer 546.0k ($0.35) · quality-reviewer 306.5k ($0.23) · skeptic 60.9k ($0.11) · lesson-scribe 9.5k ($0.00) · scribe 88.5k ($0.03)

**Chain total:** 2.96M tokens · $2.01 (notional on the Max plan) · 12 agent runs ·
active 0h 22m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 10-01/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 604027 | 63.2k | 1.6 |
| 10-02/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 429217 | 50.0k | 1.2 |
| 10-03/red | test-writer | sonnet medium | 2 | 1 | success | 18 | 396527 | 44.1k | 1.1 |
| 10-03/check | fixer | sonnet low | 1 | 1 | success | 4 | 84039 | 28.2k | 0.2 |
| 10-04/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 519705 | 46.1k | 1.5 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 306513 | 45.2k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 60880 | 30.5k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 17 | 461966 | 42.8k | 1.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9547 | 8.9k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 19522 | 13.0k | 0.3 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 30692 | 18.5k | 0.6 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 38282 | 21.4k | 0.9 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 4 | 0 | 0.0 | 0.0 |  |  |
| polish | 4 | 0 | 0.4 | 0.1 |  |  |
| check | 5 | 1 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 10.0 | 6.7 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 0 | 1 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 10-03 | check | 1 | 1 forbid pattern(s) matched |  |
