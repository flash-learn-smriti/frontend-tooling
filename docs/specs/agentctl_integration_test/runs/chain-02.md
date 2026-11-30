---
tags: [chain-run]
topic: agentctl_integration_test
chain: "02"
finished: 2026-11-30
cost_usd: 2.27
tokens_m: 2.42
tokens: 2416848
tokens_input: 190
tokens_output: 46275
tokens_cache_read: 1925213
tokens_cache_write: 445170
agent_runs: 20
opus_cost_usd: 0.00
review_cost_usd: 0.90
gate_failures: 4
halts: 0
max_rung: 2
runs: 4
active_minutes: 104.7
halted_minutes: 87.2
slept_minutes: 2.6
gate_minutes: 35.0
deferred_findings: 0
overrides: 0
---
# Chain 02 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 02-01 | red | test-writer | 2 | 2 | 12 | 38.3k | 345.8k | 0.0k / 6.1k / 339.6k | $0.30 |
| 02-01 | green | implementer | 1 | 1 | 4 | 24.5k | 94.6k | 0.0k / 1.2k / 93.4k | $0.12 |
| 02-02 | red | test-writer | 2 | 1 | 6 | 36.1k | 192.5k | 0.0k / 3.1k / 189.4k | $0.16 |
| 02-02 | green | implementer | 1 | 1 | 5 | 27.1k | 124.5k | 0.0k / 1.4k / 123.0k | $0.10 |
| 02-03 | red | test-writer | 2 | 1 | 15 | 42.0k | 531.2k | 0.0k / 8.7k / 522.5k | $0.27 |
| 02-03 | green | implementer | 1 | 1 | 4 | 33.6k | 125.0k | 0.0k / 2.3k / 122.7k | $0.14 |
| chain-gate | agentctl | fixer | 1 | 2 | 9 | 20.3k | 168.0k | 0.0k / 1.4k / 166.6k | $0.16 |
| chain-gate |  | fixer | 1 | 2 | 4 | 19.5k | 76.0k | 0.0k / 1.0k / 75.0k | $0.11 |
| review | spec/02-01 | spec-reviewer | — | 1 | 3 | 27.3k | 74.4k | 0.0k / 1.1k / 73.4k | $0.12 |
| review | spec/02-02 | spec-reviewer | — | 1 | 4 | 28.2k | 103.5k | 0.0k / 1.8k / 101.7k | $0.11 |
| review | spec/02-03 | spec-reviewer | — | 1 | 3 | 37.2k | 103.5k | 0.0k / 1.8k / 101.6k | $0.15 |
| review | quality/B1 | quality-reviewer | — | 1 | 4 | 40.8k | 143.9k | 0.0k / 2.7k / 141.1k | $0.18 |
| review | quality/B1-skeptic | skeptic | — | 1 | 2 | 32.5k | 64.9k | 0.0k / 0.9k / 63.9k | $0.14 |
| review | quality/Q1-fix | fixer | 1 | 1 | 6 | 30.1k | 160.8k | 0.0k / 3.1k / 157.6k | $0.13 |
| review | quality/gate | fixer | 1 | 1 | 4 | 19.6k | 77.5k | 0.0k / 0.9k / 76.7k | $0.06 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.2k | 10.2k | 0.0k / 1.0k / 9.2k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 12.9k | 20.7k | 0.0k / 7.8k / 12.9k | $0.01 |

**Per role:** test-writer 1.07M ($0.73) · implementer 344.1k ($0.36) · fixer 482.3k ($0.47) · spec-reviewer 281.4k ($0.38) · quality-reviewer 143.9k ($0.18) · skeptic 64.9k ($0.14) · lesson-scribe 10.2k ($0.00) · scribe 20.7k ($0.01)

**Chain total:** 2.42M tokens · $2.27 (notional on the Max plan) · 20 agent runs ·
active 1h 44m · halted 1h 27m · slept on usage limits 0h 2m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 02-01/red | test-writer | sonnet medium | 2 | 1 | success | 2 | 24229 | 24.1k | 0.0 |
| 02-01/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 321539 | 38.3k | 0.7 |
| 02-01/green | implementer | sonnet low | 1 | 1 | success | 5 | 94626 | 24.5k | 0.2 |
| 02-02/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 192511 | 36.1k | 0.5 |
| 02-02/green | implementer | sonnet low | 1 | 1 | success | 8 | 124487 | 27.1k | 0.3 |
| 02-03/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 531222 | 42.0k | 0.9 |
| 02-03/green | implementer | sonnet low | 1 | 1 | success | 9 | 124975 | 33.6k | 0.3 |
| chain-gate/agentctl | fixer | sonnet low | 1 | 1 | success | 5 | 74186 | 19.4k | 0.9 |
| chain-gate/agentctl | fixer | sonnet low | 1 | 1 | success | 6 | 93812 | 20.3k | 1.1 |
| chain-gate | fixer | sonnet low | 1 | 1 | success | 3 | 39228 | 19.5k | 0.1 |
| chain-gate | fixer | sonnet low | 1 | 1 | success | 3 | 36741 | 18.3k | 0.1 |
| review/spec/02-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 74446 | 27.3k | 0.1 |
| review/spec/02-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 103513 | 28.2k | 0.3 |
| review/spec/02-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 103464 | 37.2k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 143857 | 40.8k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 64851 | 32.5k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 11 | 160776 | 30.1k | 0.5 |
| review/quality/gate | fixer | sonnet low | 1 | 1 | success | 5 | 77531 | 19.6k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10155 | 9.2k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 20699 | 12.9k | 0.4 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 3 | 0 | 0.0 | 0.0 |  |  |
| green | 3 | 0 | 0.1 | 0.0 |  |  |
| polish | 3 | 0 | 0.3 | 0.1 |  |  |
| check | 3 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 6 | 4 | 34.6 | 21.7 | 31 | 125 |
| quick | 3 | 0 | 0.0 | 0.0 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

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
| gate | chain | chain-gate | 3 | failed: test |  |
| gate | review/quality/gate | chain-gate | 1 | failed: format |  |
