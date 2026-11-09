---
tags: [chain-run]
topic: agentctl_constraints
chain: "01"
finished: 2026-11-09
cost_usd: 2.79
tokens_m: 2.63
tokens: 2631986
tokens_input: 212
tokens_output: 39780
tokens_cache_read: 2035903
tokens_cache_write: 556091
agent_runs: 23
opus_cost_usd: 0.00
review_cost_usd: 0.97
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 28.4
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 16.9
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 6 | 36.8k | 201.1k | 0.0k / 3.2k / 197.8k | $0.20 |
| 01-01 | green | implementer | 1 | 1 | 4 | 30.9k | 119.1k | 0.0k / 1.3k / 117.8k | $0.15 |
| 01-02 | red | test-writer | 2 | 1 | 6 | 37.9k | 208.1k | 0.0k / 3.9k / 204.2k | $0.17 |
| 01-02 | green | implementer | 1 | 1 | 4 | 34.8k | 131.5k | 0.0k / 2.5k / 129.0k | $0.14 |
| 01-03 | red | test-writer | 2 | 1 | 4 | 34.2k | 129.7k | 0.0k / 1.5k / 128.2k | $0.13 |
| 01-03 | green | implementer | 1 | 1 | 4 | 30.2k | 116.6k | 0.0k / 1.0k / 115.6k | $0.11 |
| 01-04 | red | test-writer | 2 | 1 | 3 | 32.2k | 94.2k | 0.0k / 1.1k / 93.0k | $0.11 |
| 01-04 | green | implementer | 1 | 1 | 3 | 28.1k | 79.1k | 0.0k / 0.7k / 78.3k | $0.09 |
| 01-05 | red | test-writer | 2 | 1 | 5 | 40.7k | 184.1k | 0.0k / 3.6k / 180.4k | $0.18 |
| 01-05 | green | implementer | 1 | 1 | 6 | 35.6k | 201.7k | 0.0k / 2.7k / 199.1k | $0.16 |
| 01-06 | red | test-writer | 2 | 1 | 3 | 43.6k | 117.6k | 0.0k / 2.4k / 115.1k | $0.17 |
| 01-06 | green | implementer | 1 | 1 | 4 | 34.1k | 134.2k | 0.0k / 1.2k / 133.0k | $0.13 |
| chain-gate |  | fixer | 1 | 1 | 3 | 23.7k | 70.7k | 0.0k / 0.4k / 70.2k | $0.08 |
| review | spec/01-01 | spec-reviewer | — | 1 | 5 | 24.6k | 114.4k | 0.0k / 1.0k / 113.4k | $0.12 |
| review | spec/01-02 | spec-reviewer | — | 1 | 4 | 28.2k | 103.2k | 0.0k / 1.1k / 102.0k | $0.10 |
| review | spec/01-03 | spec-reviewer | — | 1 | 3 | 23.6k | 67.0k | 0.0k / 1.1k / 65.9k | $0.08 |
| review | spec/01-04 | spec-reviewer | — | 1 | 4 | 20.5k | 81.0k | 0.0k / 1.4k / 79.5k | $0.08 |
| review | spec/01-05 | spec-reviewer | — | 1 | 4 | 30.1k | 102.3k | 0.0k / 1.0k / 101.3k | $0.11 |
| review | spec/01-06 | spec-reviewer | — | 1 | 3 | 25.0k | 71.1k | 0.0k / 1.9k / 69.2k | $0.10 |
| review | spec/01-06-skeptic | skeptic | — | 1 | 3 | 20.1k | 55.2k | 0.0k / 0.9k / 54.3k | $0.09 |
| review | spec/S1-fix | fixer | 1 | 1 | 5 | 28.0k | 134.7k | 0.0k / 1.7k / 133.0k | $0.11 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 38.5k | 106.3k | 0.0k / 3.6k / 102.7k | $0.18 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.9k | 9.4k | 0.0k / 0.5k / 8.9k | $0.00 |

**Per role:** test-writer 934.7k ($0.96) · implementer 782.2k ($0.78) · fixer 205.4k ($0.19) · spec-reviewer 538.9k ($0.59) · skeptic 55.2k ($0.09) · quality-reviewer 106.3k ($0.18) · lesson-scribe 9.4k ($0.00)

**Chain total:** 2.63M tokens · $2.79 (notional on the Max plan) · 23 agent runs ·
active 0h 28m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 201084 | 36.8k | 0.5 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 8 | 119088 | 30.9k | 0.3 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 208092 | 37.9k | 0.5 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 7 | 131483 | 34.8k | 0.4 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 129700 | 34.2k | 0.3 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 116566 | 30.2k | 0.2 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 5 | 94165 | 32.2k | 0.2 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 5 | 79074 | 28.1k | 0.2 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 184054 | 40.7k | 0.5 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 10 | 201742 | 35.6k | 0.4 |
| 01-06/red | test-writer | sonnet medium | 2 | 1 | success | 6 | 117564 | 43.6k | 0.3 |
| 01-06/green | implementer | sonnet low | 1 | 1 | success | 5 | 134238 | 34.1k | 0.3 |
| chain-gate | fixer | sonnet low | 1 | 1 | success | 4 | 70670 | 23.7k | 0.6 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 114394 | 24.6k | 0.2 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 103154 | 28.2k | 0.1 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 66980 | 23.6k | 0.2 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 80953 | 20.5k | 0.2 |
| review/spec/01-05 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 102313 | 30.1k | 0.2 |
| review/spec/01-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 71086 | 25.0k | 0.3 |
| review/spec/01-06-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 55174 | 20.1k | 0.1 |
| review/spec/S1-fix | fixer | sonnet low | 1 | 1 | success | 7 | 134718 | 28.0k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 106277 | 38.5k | 0.4 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9417 | 8.9k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 6 | 0 | 0.0 | 0.0 |  |  |
| green | 6 | 0 | 0.2 | 0.0 |  |  |
| polish | 6 | 0 | 0.6 | 0.1 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 3 | 1 | 16.1 | 9.0 | 51 | 27 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 1 | 0 | 1 | 0 |
| quality | 0 | 0 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | chain | chain-gate | 1 | failed: format |  |
