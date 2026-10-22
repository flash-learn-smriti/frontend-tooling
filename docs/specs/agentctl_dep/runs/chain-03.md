---
tags: [chain-run]
topic: agentctl_dep
chain: "03"
finished: 2026-10-22
cost_usd: 4.99
tokens_m: 8.42
tokens: 8420707
tokens_input: 460
tokens_output: 125451
tokens_cache_read: 7273128
tokens_cache_write: 1021668
agent_runs: 34
opus_cost_usd: 0.00
review_cost_usd: 1.35
gate_failures: 5
halts: 1
max_rung: 2
runs: 2
active_minutes: 50.2
halted_minutes: 79.6
slept_minutes: 0.0
gate_minutes: 11.9
deferred_findings: 0
overrides: 0
---
# Chain 03 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 03-01 | red | test-writer | 2 | 1 | 17 | 52.1k | 744.1k | 0.0k / 8.8k / 735.3k | $0.34 |
| 03-01 | green | implementer | 1 | 1 | 13 | 46.3k | 522.9k | 0.0k / 5.9k / 517.0k | $0.29 |
| 03-01 | green | implementer | 2 | 2 | 10 | 37.8k | 348.1k | 0.0k / 3.2k / 344.8k | $0.27 |
| 03-01 | green/arbiter | arbiter | — | 1 | 3 | 27.5k | 75.1k | 0.0k / 1.4k / 73.6k | $0.13 |
| 03-01 | green/red-fix | test-writer | 2 | 1 | 5 | 35.2k | 163.4k | 0.0k / 1.6k / 161.8k | $0.14 |
| 03-02 | red | test-writer | 2 | 1 | 15 | 60.5k | 730.5k | 0.0k / 10.8k / 719.7k | $0.38 |
| 03-02 | green | implementer | 1 | 2 | 35 | 54.7k | 1.53M | 0.1k / 0.3k / 1.53M | $0.00 |
| 03-03 | red | test-writer | 2 | 1 | 9 | 40.2k | 305.1k | 0.0k / 5.2k / 299.9k | $0.24 |
| 03-03 | green | implementer | 1 | 1 | 4 | 38.2k | 147.2k | 0.0k / 0.8k / 146.4k | $0.17 |
| 03-04 | red | test-writer | 2 | 1 | 14 | 43.8k | 525.2k | 0.0k / 7.8k / 517.3k | $0.27 |
| 03-04 | green | implementer | 1 | 1 | 4 | 47.2k | 179.1k | 0.0k / 1.7k / 177.4k | $0.19 |
| 03-05 | red | test-writer | 2 | 1 | 7 | 32.9k | 211.2k | 0.0k / 3.1k / 208.1k | $0.15 |
| 03-05 | green | implementer | 1 | 1 | 5 | 32.8k | 149.3k | 0.0k / 1.2k / 148.1k | $0.12 |
| 03-06 | red | test-writer | 2 | 1 | 10 | 48.9k | 405.4k | 0.0k / 5.8k / 399.6k | $0.26 |
| 03-06 | green | implementer | 1 | 2 | 17 | 47.6k | 676.0k | 0.0k / 6.6k / 669.3k | $0.39 |
| 03-06 | green/arbiter | arbiter | — | 1 | 5 | 28.4k | 130.8k | 0.0k / 2.2k / 128.6k | $0.15 |
| 03-06 | green/red-fix | test-writer | 2 | 1 | 4 | 33.4k | 126.7k | 0.0k / 1.0k / 125.7k | $0.12 |
| review | spec/03-01 | spec-reviewer | — | 1 | 5 | 29.9k | 126.7k | 0.0k / 1.9k / 124.8k | $0.15 |
| review | spec/03-02 | spec-reviewer | — | 1 | 7 | 36.9k | 202.4k | 0.0k / 2.2k / 200.2k | $0.16 |
| review | spec/03-03 | spec-reviewer | — | 1 | 4 | 20.2k | 78.0k | 0.0k / 1.1k / 76.9k | $0.07 |
| review | spec/03-04 | spec-reviewer | — | 1 | 7 | 28.1k | 174.7k | 0.0k / 2.0k / 172.7k | $0.12 |
| review | spec/03-05 | spec-reviewer | — | 1 | 4 | 28.2k | 90.6k | 0.0k / 1.2k / 89.3k | $0.10 |
| review | spec/03-06 | spec-reviewer | — | 1 | 6 | 36.8k | 172.0k | 0.0k / 2.4k / 169.6k | $0.16 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 44.4k | 242.2k | 0.0k / 5.9k / 236.3k | $0.24 |
| review | quality/B2 | quality-reviewer | — | 1 | 4 | 25.8k | 84.4k | 0.0k / 1.6k / 82.8k | $0.10 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 35.7k | 100.6k | 0.0k / 0.8k / 99.8k | $0.16 |
| review | quality/Q1-fix | fixer | 1 | 1 | 3 | 26.0k | 74.5k | 0.0k / 1.0k / 73.5k | $0.10 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 10.9k | 11.7k | 0.0k / 0.8k / 10.9k | $0.00 |
| wrapup | lessons-merge | scribe | — | 3 | 3 | 20.9k | 91.3k | 0.0k / 37.0k / 54.2k | $0.03 |

**Per role:** test-writer 3.21M ($1.89) · implementer 3.55M ($1.43) · arbiter 205.9k ($0.28) · spec-reviewer 844.3k ($0.76) · quality-reviewer 326.6k ($0.34) · skeptic 100.6k ($0.16) · fixer 74.5k ($0.10) · lesson-scribe 11.7k ($0.00) · scribe 91.3k ($0.03)

**Chain total:** 8.42M tokens · $4.99 (notional on the Max plan) · 34 agent runs ·
active 0h 50m · halted 1h 19m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 03-01/red | test-writer | sonnet medium | 2 | 1 | success | 19 | 744119 | 52.1k | 5.3 |
| 03-01/green | implementer | sonnet low | 1 | 1 | success | 23 | 522876 | 46.3k | 8.9 |
| 03-01/green | implementer | sonnet medium | 2 | 2 | success | 9 | 288384 | 37.8k | 0.5 |
| 03-01/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 5 | 75074 | 27.5k | 0.2 |
| 03-01/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 8 | 163394 | 35.2k | 0.3 |
| 03-01/green | implementer | sonnet medium | 2 | 1 | success | 3 | 59689 | 29.8k | 0.1 |
| 03-02/red | test-writer | sonnet medium | 2 | 1 | success | 22 | 730524 | 60.5k | 1.5 |
| 03-02/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 23 | 1046877 | 54.7k | 0.0 |
| 03-02/green | implementer | sonnet low | 1 | 2 | budget_exceeded | 12 | 484697 | 48.1k | 0.0 |
| 03-03/red | test-writer | sonnet medium | 2 | 1 | success | 14 | 305110 | 40.2k | 1.1 |
| 03-03/green | implementer | sonnet low | 1 | 1 | success | 6 | 147234 | 38.2k | 0.8 |
| 03-04/red | test-writer | sonnet medium | 2 | 1 | success | 20 | 525171 | 43.8k | 1.5 |
| 03-04/green | implementer | sonnet low | 1 | 1 | success | 9 | 179101 | 47.2k | 0.4 |
| 03-05/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 211242 | 32.9k | 0.8 |
| 03-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 149341 | 32.8k | 0.3 |
| 03-06/red | test-writer | sonnet medium | 2 | 1 | success | 11 | 405436 | 48.9k | 1.0 |
| 03-06/green | implementer | sonnet low | 1 | 1 | success | 17 | 580304 | 47.6k | 1.1 |
| 03-06/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 9 | 130824 | 28.4k | 0.4 |
| 03-06/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 6 | 126693 | 33.4k | 0.3 |
| 03-06/green | implementer | sonnet low | 1 | 1 | success | 4 | 95656 | 32.5k | 0.3 |
| review/spec/03-01 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 126656 | 29.9k | 0.3 |
| review/spec/03-02 | spec-reviewer | sonnet high | 0 | 1 | success | 13 | 202375 | 36.9k | 0.5 |
| review/spec/03-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 77965 | 20.2k | 0.2 |
| review/spec/03-04 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 174714 | 28.1k | 0.4 |
| review/spec/03-05 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 90553 | 28.2k | 0.3 |
| review/spec/03-06 | spec-reviewer | sonnet high | 0 | 1 | success | 13 | 171998 | 36.8k | 0.4 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 242209 | 44.4k | 0.8 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 84440 | 25.8k | 0.3 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 100608 | 35.7k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 5 | 74487 | 26.0k | 0.3 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 11702 | 10.9k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 20285 | 13.1k | 0.4 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 34777 | 20.2k | 0.8 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 36192 | 20.9k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 8 | 0 | 0.3 | 0.2 |  |  |
| green | 9 | 3 | 1.1 | 0.4 |  |  |
| t | 2 | 2 | 0.0 | 0.0 |  |  |
| polish | 6 | 0 | 0.9 | 0.3 |  |  |
| check | 6 | 0 | 0.0 | 0.0 |  |  |
| chain-gate | 2 | 0 | 9.7 | 6.5 | 26 | 24 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 0 | 1 | 0 |

## Disputes

| Step | Ruling |
| --- | --- |
| 03-01 | test_wrong |
| 03-06 | test_wrong |

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 03-01 | green | 1 | 2 planned test(s) fail; verify failed: cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/run/deps_applier_test.dart |  |
| gate | 03-01/green/arbiter | t | 1 | 4 passed, 2 failed |  |
| gate | 03-02 | green | 2 | 2 planned test(s) fail; verify failed: cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/deps_phase_test.dart test/chain/presentation/phases/phase_registration_test.dart |  |
| gate | 03-06/green/arbiter | t | 1 | 3 passed, 2 failed |  |
| halt | 03-02/green |  | 1 | step too big: 2 runs went over the 1000000-token run limit |  |
