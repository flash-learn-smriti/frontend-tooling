---
tags: [chain-run]
topic: break_chain_runner
chain: "07"
finished: 2026-10-18
cost_usd: 3.65
tokens_m: 5.49
tokens: 5489279
tokens_input: 326
tokens_output: 104776
tokens_cache_read: 4743037
tokens_cache_write: 641140
agent_runs: 25
opus_cost_usd: 0.00
review_cost_usd: 1.96
gate_failures: 1
halts: 1
max_rung: 1
runs: 2
active_minutes: 36.8
halted_minutes: 0.9
slept_minutes: 112.1
gate_minutes: 16.9
deferred_findings: 0
overrides: 0
---
# Chain 07 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 07-01 | green | implementer | 1 | 1 | 14 | 31.5k | 404.0k | 0.0k / 2.9k / 401.1k | $0.16 |
| 07-02 | green | implementer | 1 | 1 | 21 | 53.8k | 911.7k | 0.0k / 12.8k / 898.9k | $0.40 |
| 07-03 | green | implementer | 1 | 1 | 20 | 61.1k | 981.0k | 0.0k / 13.1k / 967.8k | $0.44 |
| 07-04 | red | test-writer | 2 | 1 | 10 | 39.7k | 332.1k | 0.0k / 6.8k / 325.2k | $0.24 |
| 07-05 | green | implementer | 1 | 2 | 12 | 31.2k | 300.2k | 0.0k / 3.2k / 296.9k | $0.24 |
| 07-06 | green | implementer | 1 | 1 | 5 | 25.5k | 121.8k | 0.0k / 1.8k / 120.0k | $0.10 |
| 07-07 | green | implementer | 1 | 1 | 4 | 27.2k | 101.7k | 0.0k / 0.9k / 100.8k | $0.10 |
| review | spec/07-01 | spec-reviewer | — | 1 | 4 | 22.7k | 81.7k | 0.0k / 1.0k / 80.8k | $0.11 |
| review | spec/07-02 | spec-reviewer | — | 1 | 10 | 41.1k | 353.2k | 0.0k / 4.1k / 349.1k | $0.21 |
| review | spec/07-03 | spec-reviewer | — | 1 | 6 | 41.8k | 221.1k | 0.0k / 3.3k / 217.8k | $0.19 |
| review | spec/07-05 | spec-reviewer | — | 1 | 3 | 22.2k | 66.2k | 0.0k / 0.9k / 65.3k | $0.08 |
| review | spec/07-06 | spec-reviewer | — | 1 | 4 | 21.1k | 82.7k | 0.0k / 0.8k / 81.8k | $0.07 |
| review | spec/07-07 | spec-reviewer | — | 1 | 3 | 17.7k | 51.5k | 0.0k / 0.7k / 50.8k | $0.05 |
| review | quality/B1 | quality-reviewer | — | 1 | 11 | 49.5k | 450.3k | 0.0k / 6.7k / 443.6k | $0.29 |
| review | quality/B2 | quality-reviewer | — | 1 | 5 | 33.9k | 158.1k | 0.0k / 3.0k / 155.1k | $0.15 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 29.0k | 87.2k | 0.0k / 1.0k / 86.2k | $0.13 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 29.9k | 88.3k | 0.0k / 1.3k / 87.0k | $0.11 |
| review | quality/Q1-fix | fixer | 1 | 1 | 10 | 38.3k | 296.9k | 0.0k / 6.5k / 290.4k | $0.24 |
| review | quality/Q2-fix | fixer | 1 | 1 | 3 | 24.7k | 70.1k | 0.0k / 0.8k / 69.2k | $0.08 |
| review | quality/Q3-fix | fixer | 1 | 1 | 3 | 24.5k | 69.8k | 0.0k / 0.9k / 68.9k | $0.08 |
| review | quality/Q4-fix | fixer | 1 | 1 | 7 | 31.4k | 183.7k | 0.0k / 4.0k / 179.7k | $0.15 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 9.7k | 10.6k | 0.0k / 0.9k / 9.6k | $0.00 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 19.0k | 65.1k | 0.0k / 27.1k / 38.0k | $0.02 |

**Per role:** implementer 2.82M ($1.44) · test-writer 332.1k ($0.24) · spec-reviewer 856.5k ($0.71) · quality-reviewer 608.5k ($0.44) · skeptic 175.6k ($0.25) · fixer 620.6k ($0.56) · lesson-scribe 10.6k ($0.00) · scribe 65.1k ($0.02)

**Chain total:** 5.49M tokens · $3.65 (notional on the Max plan) · 25 agent runs ·
active 0h 36m · halted 0h 0m · slept on usage limits 1h 52m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 07-01/green | implementer | sonnet low | 1 | 1 | success | 17 | 404027 | 31.5k | 2.4 |
| 07-02/green | implementer | sonnet low | 1 | 1 | success | 25 | 911668 | 53.8k | 1.6 |
| 07-03/green | implementer | sonnet low | 1 | 1 | success | 23 | 980995 | 61.1k | 1.9 |
| 07-04/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 332104 | 39.7k | 1.1 |
| 07-05/green | implementer | sonnet low | 1 | 1 | success | 2 | 23351 | 23.2k | 0.1 |
| 07-05/green | implementer | sonnet low | 1 | 1 | success | 11 | 276827 | 31.2k | 0.6 |
| 07-06/green | implementer | sonnet low | 1 | 1 | success | 6 | 121786 | 25.5k | 0.3 |
| 07-07/green | implementer | sonnet low | 1 | 1 | success | 6 | 101724 | 27.2k | 0.2 |
| review/spec/07-01 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 81743 | 22.7k | 0.1 |
| review/spec/07-02 | spec-reviewer | sonnet high | 0 | 1 | success | 15 | 353249 | 41.1k | 0.6 |
| review/spec/07-03 | spec-reviewer | sonnet high | 0 | 1 | success | 14 | 221120 | 41.8k | 0.5 |
| review/spec/07-05 | spec-reviewer | sonnet high | 0 | 1 | success | 4 | 66160 | 22.2k | 0.1 |
| review/spec/07-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 82668 | 21.1k | 0.1 |
| review/spec/07-07 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 51542 | 17.7k | 0.1 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 22 | 450331 | 49.5k | 0.9 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 158132 | 33.9k | 0.4 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 87237 | 29.0k | 0.2 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 88346 | 29.9k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 30 | 296924 | 38.3k | 1.0 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 5 | 70072 | 24.7k | 0.2 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 5 | 69847 | 24.5k | 0.3 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 17 | 183734 | 31.4k | 0.8 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 10586 | 9.7k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 32754 | 19.0k | 0.7 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 32352 | 19.0k | 0.7 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 6 | 0 | 0.3 | 0.1 |  |  |
| polish | 7 | 0 | 1.5 | 0.6 |  |  |
| check | 7 | 0 | 5.4 | 1.7 |  |  |
| red | 2 | 1 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.1 | 6.2 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 4 | 0 | 0.6 | 0.3 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 4 | 0 | 4 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 07-04 | red | 1 | characterize: 2 planned case(s) fail: tool/agentctl/test/chain/presentation/phases/phase_registration_test.dart: "a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5)", tool/agentctl/test/chain/presentation/phases/phase_registration_test.dart: "a strict step without goldens runs no snap gate (A5)" |  |
| halt | 07-04/red |  | 1 | characterize: 2 planned case(s) fail: tool/agentctl/test/chain/presentation/phases/phase_registration_test.dart: "a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5)", tool/agentctl/test/chain/presentation/phases/phase_registration_test.dart: "a strict step without goldens runs no snap gate (A5)" |  |
