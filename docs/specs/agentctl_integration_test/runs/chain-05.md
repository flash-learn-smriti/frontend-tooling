---
tags: [chain-run]
topic: agentctl_integration_test
chain: "05"
finished: 2026-11-30
cost_usd: 2.64
tokens_m: 3.37
tokens: 3372776
tokens_input: 242
tokens_output: 49726
tokens_cache_read: 2849548
tokens_cache_write: 473260
agent_runs: 20
opus_cost_usd: 0.00
review_cost_usd: 0.87
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 21.3
halted_minutes: 0.0
slept_minutes: 47.0
gate_minutes: 10.3
deferred_findings: 0
overrides: 0
---
# Chain 05 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 05-01 | red | test-writer | 2 | 1 | 4 | 29.4k | 104.9k | 0.0k / 1.4k / 103.6k | $0.11 |
| 05-01 | green | implementer | 1 | 1 | 4 | 27.6k | 102.7k | 0.0k / 1.1k / 101.6k | $0.10 |
| 05-02 | red | test-writer | 2 | 2 | 14 | 47.2k | 487.9k | 0.0k / 8.4k / 479.5k | $0.36 |
| 05-02 | green | implementer | 1 | 1 | 8 | 31.8k | 237.0k | 0.0k / 2.0k / 234.9k | $0.14 |
| 05-03 | red | test-writer | 2 | 1 | 13 | 52.1k | 548.3k | 0.0k / 8.3k / 539.9k | $0.31 |
| 05-03 | green | implementer | 1 | 1 | 11 | 33.3k | 337.4k | 0.0k / 3.2k / 334.2k | $0.16 |
| 05-04 | red | test-writer | 2 | 1 | 8 | 29.4k | 197.6k | 0.0k / 2.9k / 194.7k | $0.13 |
| 05-05 | red | test-writer | 2 | 1 | 10 | 43.0k | 366.5k | 0.0k / 6.4k / 360.1k | $0.23 |
| 05-05 | green | implementer | 1 | 1 | 4 | 34.9k | 130.8k | 0.0k / 3.3k / 127.4k | $0.15 |
| chain-gate | feature_deck | fixer | 1 | 1 | 5 | 20.0k | 96.9k | 0.0k / 0.8k / 96.1k | $0.07 |
| review | spec/05-01 | spec-reviewer | — | 1 | 2 | 25.2k | 44.3k | 0.0k / 0.6k / 43.7k | $0.11 |
| review | spec/05-02 | spec-reviewer | — | 1 | 3 | 25.7k | 70.8k | 0.0k / 1.0k / 69.8k | $0.09 |
| review | spec/05-03 | spec-reviewer | — | 1 | 6 | 28.4k | 153.7k | 0.0k / 1.6k / 152.1k | $0.11 |
| review | spec/05-05 | spec-reviewer | — | 1 | 3 | 24.4k | 69.6k | 0.0k / 0.9k / 68.6k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 34.8k | 98.2k | 0.0k / 3.3k / 94.9k | $0.16 |
| review | quality/B1-skeptic | skeptic | — | 1 | 6 | 32.6k | 188.3k | 0.0k / 2.9k / 185.3k | $0.18 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 22.5k | 63.4k | 0.0k / 0.4k / 63.0k | $0.07 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 22.9k | 64.6k | 0.0k / 0.7k / 63.9k | $0.07 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.3k | 9.8k | 0.0k / 0.5k / 9.3k | $0.00 |

**Per role:** test-writer 1.71M ($1.13) · implementer 807.9k ($0.55) · fixer 225.0k ($0.22) · spec-reviewer 338.4k ($0.40) · quality-reviewer 98.2k ($0.16) · skeptic 188.3k ($0.18) · lesson-scribe 9.8k ($0.00)

**Chain total:** 3.37M tokens · $2.64 (notional on the Max plan) · 20 agent runs ·
active 0h 21m · halted 0h 0m · slept on usage limits 0h 47m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 05-01/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 104935 | 29.4k | 0.3 |
| 05-01/green | implementer | sonnet low | 1 | 1 | success | 7 | 102743 | 27.6k | 0.1 |
| 05-02/red | test-writer | sonnet medium | 2 | 1 | success | 20 | 407291 | 47.2k | 0.8 |
| 05-02/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 80650 | 27.6k | 0.2 |
| 05-02/green | implementer | sonnet low | 1 | 1 | success | 9 | 236997 | 31.8k | 0.4 |
| 05-03/red | test-writer | sonnet medium | 2 | 1 | success | 24 | 548296 | 52.1k | 1.0 |
| 05-03/green | implementer | sonnet low | 1 | 1 | success | 16 | 337413 | 33.3k | 0.5 |
| 05-04/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 197642 | 29.4k | 0.4 |
| 05-05/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 366509 | 43.0k | 0.7 |
| 05-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 130752 | 34.9k | 0.3 |
| chain-gate/feature_deck | fixer | sonnet low | 1 | 1 | success | 7 | 96930 | 20.0k | 0.9 |
| review/spec/05-01 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 44338 | 25.2k | 0.1 |
| review/spec/05-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 70783 | 25.7k | 0.1 |
| review/spec/05-03 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 153670 | 28.4k | 0.2 |
| review/spec/05-05 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 69575 | 24.4k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 98150 | 34.8k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 12 | 188253 | 32.6k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 4 | 63431 | 22.5k | 0.1 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 64597 | 22.9k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9821 | 9.3k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 5 | 0 | 0.0 | 0.0 |  |  |
| green | 4 | 0 | 0.1 | 0.1 |  |  |
| polish | 5 | 0 | 0.5 | 0.1 |  |  |
| check | 5 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 3 | 1 | 9.6 | 5.4 | 28 | 50 |
| quick | 3 | 0 | 0.1 | 0.0 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 3 | 1 | 2 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | chain | chain-gate | 1 | failed: test |  |
