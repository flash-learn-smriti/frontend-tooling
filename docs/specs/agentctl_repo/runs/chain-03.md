---
tags: [chain-run]
topic: agentctl_repo
chain: "03"
finished: 2026-10-12
cost_usd: 1.12
tokens_m: 1.20
tokens: 1201963
tokens_input: 72
tokens_output: 17343
tokens_cache_read: 959842
tokens_cache_write: 224706
agent_runs: 8
opus_cost_usd: 0.00
review_cost_usd: 1.12
gate_failures: 0
halts: 0
max_rung: 0
runs: 1
active_minutes: 9.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 5.8
deferred_findings: 0
overrides: 0
---
# Chain 03 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 41.4k | 253.8k | 0.0k / 4.3k / 249.5k | $0.23 |
| review | quality/B2 | quality-reviewer | — | 1 | 10 | 50.1k | 397.1k | 0.0k / 5.1k / 392.0k | $0.26 |
| review | quality/B3 | quality-reviewer | — | 1 | 4 | 37.6k | 142.1k | 0.0k / 2.1k / 140.0k | $0.15 |
| review | quality/B4 | quality-reviewer | — | 1 | 4 | 27.1k | 105.0k | 0.0k / 1.8k / 103.2k | $0.11 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 32.4k | 94.3k | 0.0k / 1.1k / 93.2k | $0.15 |
| review | quality/B3-skeptic | skeptic | — | 1 | 3 | 34.7k | 99.6k | 0.0k / 1.0k / 98.6k | $0.13 |
| review | quality/B4-skeptic | skeptic | — | 1 | 4 | 25.5k | 100.0k | 0.0k / 1.0k / 99.0k | $0.09 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.1k | 10.1k | 0.0k / 1.0k / 9.1k | $0.00 |

**Per role:** quality-reviewer 898.0k ($0.75) · skeptic 293.9k ($0.37) · lesson-scribe 10.1k ($0.00)

**Chain total:** 1.20M tokens · $1.12 (notional on the Max plan) · 8 agent runs ·
active 0h 9m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 253794 | 41.4k | 0.6 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 19 | 397093 | 50.1k | 1.0 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 142117 | 37.6k | 0.3 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 104954 | 27.1k | 0.3 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 94344 | 32.4k | 0.2 |
| review/quality/B3-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 99622 | 34.7k | 0.2 |
| review/quality/B4-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 99952 | 25.5k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10087 | 9.1k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 1 | 0 | 5.8 | 5.8 | 24 | 0 |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| quality | 3 | 0 | 3 | 0 |

## Disputes

_No test was disputed._

## Failures

_No gate failed and nothing halted._
