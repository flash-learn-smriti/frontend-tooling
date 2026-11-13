---
tags: [chain-run]
topic: agentctl_commands
chain: "01"
finished: 2026-10-21
cost_usd: 2.98
tokens_m: 3.62
tokens: 3617493
tokens_input: 260
tokens_output: 95270
tokens_cache_read: 2983370
tokens_cache_write: 538593
agent_runs: 23
opus_cost_usd: 0.36
review_cost_usd: 0.93
gate_failures: 4
halts: 1
max_rung: 2
runs: 2
active_minutes: 35.0
halted_minutes: 724.2
slept_minutes: 0.0
gate_minutes: 16.2
deferred_findings: 0
overrides: 1
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 7 | 34.2k | 213.9k | 0.0k / 4.3k / 209.6k | $0.20 |
| 01-01 | green | implementer | 1 | 2 | 27 | 37.4k | 836.2k | 0.1k / 7.9k / 828.2k | $0.41 |
| 01-01 | green/arbiter | arbiter | — | 1 | 6 | 22.9k | 130.5k | 0.0k / 2.7k / 127.7k | $0.13 |
| 01-01 | green/red-fix | test-writer | 2 | 1 | 5 | 29.9k | 142.5k | 0.0k / 0.9k / 141.6k | $0.11 |
| 01-01 | check | fixer | 1 | 1 | 6 | 27.1k | 152.9k | 0.0k / 1.6k / 151.2k | $0.12 |
| 01-01 | check | fixer | 4 | 1 | 6 | 31.9k | 176.4k | 0.0k / 4.0k / 172.4k | $0.36 |
| 01-02 | red | test-writer | 2 | 1 | 6 | 32.1k | 174.8k | 0.0k / 5.1k / 169.7k | $0.19 |
| 01-03 | red | test-writer | 2 | 1 | 3 | 29.5k | 82.3k | 0.0k / 2.5k / 79.8k | $0.11 |
| 01-04 | red | test-writer | 2 | 1 | 6 | 29.5k | 155.6k | 0.0k / 2.7k / 152.8k | $0.12 |
| 01-05 | red | test-writer | 2 | 1 | 5 | 27.4k | 127.4k | 0.0k / 1.5k / 125.9k | $0.10 |
| 01-06 | green | implementer | 1 | 1 | 7 | 31.4k | 202.9k | 0.0k / 2.5k / 200.4k | $0.17 |
| review | spec/01-01 | spec-reviewer | — | 1 | 3 | 20.4k | 60.8k | 0.0k / 1.2k / 59.6k | $0.10 |
| review | spec/01-06 | spec-reviewer | — | 1 | 4 | 18.8k | 73.8k | 0.0k / 1.1k / 72.7k | $0.07 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 39.2k | 238.3k | 0.0k / 3.9k / 234.4k | $0.20 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 30.1k | 109.2k | 0.0k / 2.4k / 106.9k | $0.15 |
| review | quality/Q1-fix | fixer | 1 | 1 | 6 | 25.6k | 144.6k | 0.0k / 1.5k / 143.1k | $0.11 |
| review | quality/Q3-fix | fixer | 1 | 1 | 8 | 33.6k | 237.3k | 0.0k / 5.5k / 231.8k | $0.18 |
| review | quality/gate/agentctl | fixer | 1 | 1 | 10 | 27.6k | 255.0k | 0.0k / 2.1k / 252.9k | $0.13 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.7k | 11.6k | 0.0k / 1.9k / 9.7k | $0.00 |
| wrapup | lessons-merge | scribe | — | 3 | 3 | 19.4k | 91.7k | 0.0k / 40.1k / 51.6k | $0.03 |

**Per role:** test-writer 896.4k ($0.84) · implementer 1.04M ($0.57) · arbiter 130.5k ($0.13) · fixer 966.1k ($0.89) · spec-reviewer 134.6k ($0.16) · quality-reviewer 238.3k ($0.20) · skeptic 109.2k ($0.15) · lesson-scribe 11.6k ($0.00) · scribe 91.7k ($0.03)

**Chain total:** 3.62M tokens · $2.98 (notional on the Max plan) · 23 agent runs ·
active 0h 34m · halted 12h 4m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 213872 | 34.2k | 0.6 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 22 | 628259 | 37.4k | 1.5 |
| 01-01/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 11 | 130478 | 22.9k | 0.5 |
| 01-01/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 6 | 142509 | 29.9k | 0.3 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 11 | 207942 | 32.8k | 0.6 |
| 01-01/check | fixer | sonnet low | 1 | 1 | success | 7 | 152871 | 27.1k | 0.5 |
| 01-01/check | fixer | opus medium | 4 | 2 | success | 7 | 176369 | 31.9k | 0.9 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 174803 | 32.1k | 0.6 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 5 | 82290 | 29.5k | 0.3 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 155550 | 29.5k | 0.4 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 7 | 127386 | 27.4k | 0.3 |
| 01-06/green | implementer | sonnet low | 1 | 1 | success | 12 | 202894 | 31.4k | 0.5 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 60800 | 20.4k | 0.2 |
| review/spec/01-06 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 73803 | 18.8k | 2.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 238344 | 39.2k | 0.6 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 9 | 109225 | 30.1k | 0.3 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 7 | 144600 | 25.6k | 0.3 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 14 | 237268 | 33.6k | 0.9 |
| review/quality/gate/agentctl | fixer | sonnet low | 1 | 1 | success | 12 | 254959 | 27.6k | 0.5 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 11554 | 9.7k | 0.2 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 20651 | 13.0k | 0.4 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 37342 | 19.4k | 1.0 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 33724 | 19.2k | 0.7 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 6 | 0 | 0.1 | 0.1 |  |  |
| t | 1 | 0 | 0.0 | 0.0 |  |  |
| green | 2 | 0 | 0.1 | 0.1 |  |  |
| polish | 6 | 0 | 0.5 | 0.1 |  |  |
| check | 8 | 3 | 0.6 | 0.6 |  |  |
| chain-gate | 3 | 1 | 14.7 | 8.9 | 27 | 48 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 3 | 0 | 0.1 | 0.1 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 3 | 1 | 2 | 0 |

## Disputes

| Step | Ruling |
| --- | --- |
| 01-01 | test_wrong |

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 01-01 | check | 3 | lib/ files outside files: M tool/agentctl/lib/src/gates/domain/entities/forbid_rule.dart, M tool/agentctl/lib/src/orchestrator/roles.dart |  |
| gate | review/quality/gate | chain-gate | 1 | failed: test |  |
| halt | 01-01/check |  | 1 | two agents in a row dispute the gate |  |
