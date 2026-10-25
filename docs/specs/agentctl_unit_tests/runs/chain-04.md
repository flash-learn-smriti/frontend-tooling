---
tags: [chain-run]
topic: agentctl_unit_tests
chain: "04"
finished: 2026-10-24
cost_usd: 2.59
tokens_m: 3.50
tokens: 3504872
tokens_input: 182
tokens_output: 83615
tokens_cache_read: 3026607
tokens_cache_write: 394468
agent_runs: 13
opus_cost_usd: 0.00
review_cost_usd: 1.04
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 26.2
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 13.6
deferred_findings: 0
overrides: 0
---
# Chain 04 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 04-01 | red | test-writer | 2 | 1 | 16 | 66.6k | 824.3k | 0.0k / 15.3k / 809.0k | $0.46 |
| 04-02 | red | test-writer | 2 | 1 | 9 | 48.0k | 338.3k | 0.0k / 10.3k / 328.0k | $0.29 |
| 04-03 | red | test-writer | 2 | 1 | 11 | 46.8k | 409.8k | 0.0k / 9.4k / 400.3k | $0.28 |
| 04-04 | red | test-writer | 2 | 1 | 9 | 45.4k | 334.8k | 0.0k / 7.9k / 326.9k | $0.26 |
| 04-05 | red | test-writer | 2 | 1 | 9 | 42.9k | 326.8k | 0.0k / 8.3k / 318.5k | $0.25 |
| review | quality/B1 | quality-reviewer | — | 1 | 9 | 45.6k | 364.2k | 0.0k / 4.6k / 359.6k | $0.23 |
| review | quality/B2 | quality-reviewer | — | 1 | 5 | 32.0k | 132.3k | 0.0k / 3.3k / 129.0k | $0.14 |
| review | quality/B1-skeptic | skeptic | — | 1 | 2 | 30.1k | 60.2k | 0.0k / 1.2k / 59.0k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 5 | 27.1k | 128.1k | 0.0k / 1.1k / 127.0k | $0.10 |
| review | quality/Q2-fix | fixer | 1 | 1 | 12 | 55.2k | 509.3k | 0.0k / 14.6k / 494.7k | $0.38 |
| review | quality/gate | fixer | 1 | 1 | 2 | 23.7k | 47.3k | 0.0k / 0.4k / 47.0k | $0.07 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.1k | 9.6k | 0.0k / 0.5k / 9.1k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 12.9k | 19.7k | 0.0k / 6.8k / 12.9k | $0.01 |

**Per role:** test-writer 2.23M ($1.54) · quality-reviewer 496.6k ($0.38) · skeptic 60.2k ($0.11) · fixer 684.8k ($0.55) · lesson-scribe 9.6k ($0.00) · scribe 19.7k ($0.01)

**Chain total:** 3.50M tokens · $2.59 (notional on the Max plan) · 13 agent runs ·
active 0h 26m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 04-01/red | test-writer | sonnet medium | 2 | 1 | success | 25 | 824297 | 66.6k | 1.8 |
| 04-02/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 338320 | 48.0k | 1.1 |
| 04-03/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 409771 | 46.8k | 1.0 |
| 04-04/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 334754 | 45.4k | 0.9 |
| 04-05/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 326814 | 42.9k | 0.9 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 17 | 364220 | 45.6k | 0.7 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 132342 | 32.0k | 0.4 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 60212 | 30.1k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 6 | 128137 | 27.1k | 0.4 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 28 | 509301 | 55.2k | 1.5 |
| review/quality/gate | fixer | sonnet low | 1 | 1 | success | 3 | 47346 | 23.7k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9619 | 9.1k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 19739 | 12.9k | 0.4 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| polish | 5 | 0 | 0.4 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 3 | 1 | 13.1 | 6.6 | 27 | 48 |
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
| gate | review/quality/gate | chain-gate | 1 | failed: format |  |
