---
tags: [chain-run]
topic: break_chain_runner
chain: "05"
finished: 2026-10-18
cost_usd: 3.29
tokens_m: 6.58
tokens: 6584391
tokens_input: 332
tokens_output: 72372
tokens_cache_read: 5817694
tokens_cache_write: 693993
agent_runs: 23
opus_cost_usd: 0.00
review_cost_usd: 1.90
gate_failures: 2
halts: 0
max_rung: 1
runs: 1
active_minutes: 36.9
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 17.2
deferred_findings: 0
overrides: 0
---
# Chain 05 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 05-01 | green | implementer | 1 | 1 | 23 | 57.2k | 1.03M | 0.0k / 0.2k / 1.02M | $0.00 |
| 05-01 | polish | lint-fixer | 1 | 1 | 4 | 27.5k | 107.8k | 0.0k / 1.3k / 106.5k | $0.11 |
| 05-02 | green | implementer | 1 | 1 | 18 | 74.6k | 999.6k | 0.0k / 18.7k / 980.9k | $0.55 |
| 05-03 | green | implementer | 1 | 1 | 10 | 51.6k | 416.9k | 0.0k / 6.0k / 410.8k | $0.27 |
| 05-04 | green | implementer | 1 | 1 | 15 | 54.0k | 685.0k | 0.0k / 6.9k / 678.1k | $0.32 |
| 05-05 | green | implementer | 1 | 2 | 28 | 53.1k | 1.17M | 0.1k / 1.0k / 1.17M | $0.13 |
| review | spec/05-01 | spec-reviewer | — | 1 | 3 | 30.9k | 90.2k | 0.0k / 1.1k / 89.1k | $0.11 |
| review | spec/05-02 | spec-reviewer | — | 1 | 3 | 35.6k | 105.3k | 0.0k / 0.9k / 104.4k | $0.13 |
| review | spec/05-03 | spec-reviewer | — | 1 | 4 | 25.7k | 98.5k | 0.0k / 1.4k / 97.1k | $0.10 |
| review | spec/05-04 | spec-reviewer | — | 1 | 4 | 41.3k | 155.6k | 0.0k / 1.3k / 154.3k | $0.16 |
| review | spec/05-05 | spec-reviewer | — | 1 | 3 | 31.1k | 91.0k | 0.0k / 1.0k / 90.0k | $0.11 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 31.1k | 94.2k | 0.0k / 1.9k / 92.3k | $0.12 |
| review | quality/B2 | quality-reviewer | — | 1 | 13 | 50.3k | 538.8k | 0.0k / 5.3k / 533.5k | $0.28 |
| review | quality/B3 | quality-reviewer | — | 1 | 5 | 36.6k | 163.2k | 0.0k / 2.7k / 160.5k | $0.16 |
| review | quality/B4 | quality-reviewer | — | 1 | 5 | 36.9k | 136.0k | 0.0k / 2.9k / 133.1k | $0.16 |
| review | quality/B5 | quality-reviewer | — | 1 | 6 | 36.0k | 201.3k | 0.0k / 1.2k / 200.1k | $0.15 |
| review | quality/B1-skeptic | skeptic | — | 1 | 7 | 33.6k | 221.0k | 0.0k / 2.8k / 218.2k | $0.16 |
| review | quality/B3-skeptic | skeptic | — | 1 | 2 | 28.3k | 56.4k | 0.0k / 0.5k / 55.9k | $0.10 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 24.4k | 93.1k | 0.0k / 0.8k / 92.4k | $0.08 |
| review | quality/Q2-fix | fixer | 1 | 1 | 4 | 23.7k | 89.7k | 0.0k / 0.8k / 88.9k | $0.08 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 8.6k | 9.2k | 0.0k / 0.6k / 8.6k | $0.00 |
| wrapup | lessons-merge | scribe | — | 1 | 1 | 18.9k | 32.1k | 0.0k / 13.1k / 18.9k | $0.01 |

**Per role:** implementer 4.30M ($1.27) · lint-fixer 107.8k ($0.11) · spec-reviewer 540.6k ($0.62) · quality-reviewer 1.13M ($0.86) · skeptic 277.5k ($0.25) · fixer 182.8k ($0.16) · lesson-scribe 9.2k ($0.00) · scribe 32.1k ($0.01)

**Chain total:** 6.58M tokens · $3.29 (notional on the Max plan) · 23 agent runs ·
active 0h 36m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 05-01/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 23 | 1025082 | 57.2k | 0.0 |
| 05-01/polish | lint-fixer | sonnet low | 1 | 1 | success | 5 | 107754 | 27.5k | 0.2 |
| 05-02/green | implementer | sonnet low | 1 | 1 | success | 35 | 999649 | 74.6k | 2.1 |
| 05-03/green | implementer | sonnet low | 1 | 1 | success | 21 | 416878 | 51.6k | 0.8 |
| 05-04/green | implementer | sonnet low | 1 | 1 | success | 20 | 685020 | 54.0k | 1.2 |
| 05-05/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 24 | 1035887 | 53.1k | 0.0 |
| 05-05/green | implementer | sonnet low | 1 | 2 | success | 5 | 138397 | 35.4k | 0.3 |
| review/spec/05-01 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 90174 | 30.9k | 0.1 |
| review/spec/05-02 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 105303 | 35.6k | 0.1 |
| review/spec/05-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 98451 | 25.7k | 0.2 |
| review/spec/05-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 155635 | 41.3k | 0.2 |
| review/spec/05-05 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 91017 | 31.1k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 94226 | 31.1k | 0.2 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 23 | 538814 | 50.3k | 0.7 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 163175 | 36.6k | 0.4 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 136038 | 36.9k | 0.4 |
| review/quality/B5 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 201338 | 36.0k | 0.2 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 11 | 221041 | 33.6k | 0.4 |
| review/quality/B3-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 56447 | 28.3k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 93127 | 24.4k | 0.2 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 89686 | 23.7k | 0.2 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 9172 | 8.6k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 32080 | 18.9k | 0.7 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 6 | 1 | 0.5 | 0.1 |  |  |
| polish | 6 | 1 | 3.4 | 0.7 |  |  |
| check | 5 | 0 | 4.1 | 1.0 |  |  |
| chain-gate | 2 | 0 | 9.2 | 6.3 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 2 | 0 | 0.0 | 0.0 |  |  |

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
| gate | 05-01 | polish --then-verify | 1 | new ignore comments: '`// ignore:`. Coverage below 90 %: add tests for the uncovered ' \| 'delete a test, weaken an assertion or add `// ignore:`. A ' |  |
| gate | 05-05 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/review/review_pipeline_test.dart |  |
