---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "03"
finished: 2026-10-24
cost_usd: 2.48
tokens_m: 3.34
tokens: 3335409
tokens_input: 172
tokens_output: 83237
tokens_cache_read: 2849126
tokens_cache_write: 402874
agent_runs: 12
opus_cost_usd: 0.00
review_cost_usd: 0.84
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 25.9
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 14.2
deferred_findings: 0
overrides: 0
---
# Chain 03 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 03-01 | red | test-writer | 2 | 1 | 9 | 55.6k | 409.4k | 0.0k / 9.2k / 400.1k | $0.35 |
| 03-02 | red | test-writer | 2 | 1 | 12 | 57.1k | 541.1k | 0.0k / 9.6k / 531.5k | $0.34 |
| 03-03 | red | test-writer | 2 | 1 | 13 | 54.3k | 536.7k | 0.0k / 12.4k / 524.2k | $0.36 |
| 03-04 | red | test-writer | 2 | 1 | 13 | 48.6k | 488.4k | 0.0k / 8.3k / 480.1k | $0.29 |
| 03-05 | red | test-writer | 2 | 1 | 10 | 48.3k | 398.6k | 0.0k / 9.6k / 388.9k | $0.29 |
| review | quality/B1 | quality-reviewer | — | 1 | 4 | 34.8k | 137.4k | 0.0k / 3.0k / 134.4k | $0.18 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 23.5k | 82.1k | 0.0k / 2.3k / 79.8k | $0.10 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 31.9k | 95.1k | 0.0k / 1.1k / 93.9k | $0.15 |
| review | quality/Q1-fix | fixer | 1 | 1 | 14 | 48.5k | 555.0k | 0.0k / 12.8k / 542.2k | $0.35 |
| review | quality/gate | fixer | 1 | 1 | 2 | 23.7k | 47.4k | 0.0k / 0.4k / 47.1k | $0.07 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.0k | 9.7k | 0.0k / 0.7k / 9.0k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 20.7k | 34.6k | 0.0k / 13.9k / 20.7k | $0.01 |

**Per role:** test-writer 2.37M ($1.62) · quality-reviewer 219.5k ($0.27) · skeptic 95.1k ($0.15) · fixer 602.4k ($0.42) · lesson-scribe 9.7k ($0.00) · scribe 34.6k ($0.01)

**Chain total:** 3.34M tokens · $2.48 (notional on the Max plan) · 12 agent runs ·
active 0h 25m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 03-01/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 409378 | 55.6k | 1.0 |
| 03-02/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 541061 | 57.1k | 1.1 |
| 03-03/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 536694 | 54.3k | 1.3 |
| 03-04/red | test-writer | sonnet medium | 2 | 1 | success | 16 | 488425 | 48.6k | 0.9 |
| 03-05/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 398560 | 48.3k | 1.0 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 137396 | 34.8k | 0.4 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 82146 | 23.5k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 95100 | 31.9k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 29 | 554978 | 48.5k | 1.4 |
| review/quality/gate | fixer | sonnet low | 1 | 1 | success | 3 | 47424 | 23.7k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9683 | 9.0k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 34564 | 20.7k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| polish | 5 | 0 | 0.4 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 3 | 1 | 13.8 | 6.8 | 27 | 48 |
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
| gate | review/quality/gate | chain-gate | 1 | failed: format |  |
