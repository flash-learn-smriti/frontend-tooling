---
tags: [chain-run]
topic: agentctl_legacy
chain: "06"
finished: 2026-11-05
cost_usd: 3.32
tokens_m: 4.09
tokens: 4091551
tokens_input: 266
tokens_output: 77542
tokens_cache_read: 3404291
tokens_cache_write: 609452
agent_runs: 22
opus_cost_usd: 0.00
review_cost_usd: 1.43
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 28.3
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 11.2
deferred_findings: 0
overrides: 0
---
# Chain 06 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 06-01 | green | implementer | 1 | 1 | 7 | 35.0k | 220.3k | 0.0k / 3.7k / 216.6k | $0.16 |
| 06-02 | green | implementer | 1 | 1 | 9 | 38.2k | 306.8k | 0.0k / 4.1k / 302.7k | $0.19 |
| 06-03 | green | implementer | 1 | 1 | 9 | 48.5k | 387.2k | 0.0k / 5.2k / 382.0k | $0.25 |
| 06-04 | green | implementer | 1 | 1 | 3 | 35.1k | 92.4k | 0.0k / 3.2k / 89.3k | $0.15 |
| 06-05 | green | implementer | 1 | 1 | 7 | 29.5k | 191.1k | 0.0k / 2.5k / 188.6k | $0.13 |
| 06-06 | green | implementer | 1 | 2 | 27 | 78.2k | 1.26M | 0.1k / 25.3k / 1.24M | $0.79 |
| 06-07 | red | test-writer | 2 | 1 | 3 | 28.8k | 85.1k | 0.0k / 0.9k / 84.1k | $0.10 |
| 06-07 | green | implementer | 1 | 1 | 4 | 29.6k | 114.4k | 0.0k / 0.8k / 113.6k | $0.10 |
| review | spec/06-01 | spec-reviewer | — | 1 | 5 | 30.5k | 127.2k | 0.0k / 1.8k / 125.4k | $0.12 |
| review | spec/06-02 | spec-reviewer | — | 1 | 5 | 37.8k | 151.1k | 0.0k / 2.1k / 149.1k | $0.16 |
| review | spec/06-03 | spec-reviewer | — | 1 | 5 | 34.0k | 137.7k | 0.0k / 1.4k / 136.3k | $0.13 |
| review | spec/06-04 | spec-reviewer | — | 1 | 3 | 23.5k | 64.3k | 0.0k / 0.8k / 63.4k | $0.08 |
| review | spec/06-05 | spec-reviewer | — | 1 | 6 | 29.1k | 153.9k | 0.0k / 1.4k / 152.5k | $0.12 |
| review | spec/06-06 | spec-reviewer | — | 1 | 4 | 41.8k | 142.6k | 0.0k / 2.1k / 140.5k | $0.17 |
| review | spec/06-07 | spec-reviewer | — | 1 | 4 | 22.5k | 85.4k | 0.0k / 1.0k / 84.4k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 57.9k | 275.1k | 0.0k / 3.4k / 271.7k | $0.26 |
| review | quality/B2 | quality-reviewer | — | 1 | 3 | 31.6k | 88.4k | 0.0k / 1.3k / 87.1k | $0.12 |
| review | quality/B1-skeptic | skeptic | — | 1 | 2 | 35.5k | 68.6k | 0.0k / 0.4k / 68.1k | $0.12 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 22.9k | 89.7k | 0.0k / 0.6k / 89.1k | $0.07 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.7k | 9.1k | 0.0k / 0.4k / 8.7k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 21.5k | 36.8k | 0.0k / 15.3k / 21.5k | $0.01 |

**Per role:** implementer 2.58M ($1.77) · test-writer 85.1k ($0.10) · spec-reviewer 862.2k ($0.86) · quality-reviewer 363.5k ($0.38) · skeptic 68.6k ($0.12) · fixer 89.7k ($0.07) · lesson-scribe 9.1k ($0.00) · scribe 36.8k ($0.01)

**Chain total:** 4.09M tokens · $3.32 (notional on the Max plan) · 22 agent runs ·
active 0h 28m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 06-01/green | implementer | sonnet low | 1 | 1 | success | 20 | 220254 | 35.0k | 0.8 |
| 06-02/green | implementer | sonnet low | 1 | 1 | success | 12 | 306791 | 38.2k | 1.0 |
| 06-03/green | implementer | sonnet low | 1 | 1 | success | 26 | 387181 | 48.5k | 1.0 |
| 06-04/green | implementer | sonnet low | 1 | 1 | success | 15 | 92416 | 35.1k | 0.6 |
| 06-05/green | implementer | sonnet low | 1 | 1 | success | 8 | 191126 | 29.5k | 0.6 |
| 06-06/green | implementer | sonnet low | 1 | 1 | error_max_structured_output_retries | 12 | 312668 | 43.7k | 0.8 |
| 06-06/green | implementer | sonnet low | 1 | 2 | success | 81 | 951667 | 78.2k | 2.9 |
| 06-07/red | test-writer | sonnet medium | 2 | 1 | success | 4 | 85062 | 28.8k | 0.2 |
| 06-07/green | implementer | sonnet low | 1 | 1 | success | 6 | 114404 | 29.6k | 0.3 |
| review/spec/06-01 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 127191 | 30.5k | 0.3 |
| review/spec/06-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 151125 | 37.8k | 0.5 |
| review/spec/06-03 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 137731 | 34.0k | 0.7 |
| review/spec/06-04 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 64252 | 23.5k | 0.2 |
| review/spec/06-05 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 153909 | 29.1k | 0.4 |
| review/spec/06-06 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 142633 | 41.8k | 0.3 |
| review/spec/06-07 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 85401 | 22.5k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 275135 | 57.9k | 0.5 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 88372 | 31.6k | 0.2 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 68567 | 35.5k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 89730 | 22.9k | 0.1 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9124 | 8.7k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 36812 | 21.5k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 8 | 1 | 0.7 | 0.1 |  |  |
| polish | 7 | 0 | 1.0 | 0.3 |  |  |
| check | 7 | 0 | 1.0 | 0.5 |  |  |
| red | 1 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 8.4 | 6.1 | 27 | 25 |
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
| gate | 06-06 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/sdk_manifest_test.dart test/orchestrator_units_test.dart test/orchestrator/fs_failures_test.dart test/trusted_root_test.dart test/supervision_test.dart |  |
