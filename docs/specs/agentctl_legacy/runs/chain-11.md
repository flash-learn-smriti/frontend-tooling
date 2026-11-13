---
tags: [chain-run]
topic: agentctl_legacy
chain: "11"
finished: 2026-11-06
cost_usd: 2.82
tokens_m: 4.44
tokens: 4435922
tokens_input: 280
tokens_output: 44019
tokens_cache_read: 3806248
tokens_cache_write: 585375
agent_runs: 21
opus_cost_usd: 0.00
review_cost_usd: 1.35
gate_failures: 3
halts: 1
max_rung: 1
runs: 2
active_minutes: 23.0
halted_minutes: 8.3
slept_minutes: 0.0
gate_minutes: 8.7
deferred_findings: 0
overrides: 0
---
# Chain 11 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 11-01 | green | implementer | 1 | 1 | 5 | 37.2k | 164.7k | 0.0k / 2.1k / 162.6k | $0.15 |
| 11-02 | green | implementer | 1 | 1 | 6 | 39.1k | 208.3k | 0.0k / 3.5k / 204.8k | $0.18 |
| 11-03 | green | implementer | 1 | 1 | 6 | 33.2k | 183.9k | 0.0k / 1.9k / 182.0k | $0.14 |
| 11-04 | green | implementer | 1 | 1 | 7 | 38.9k | 241.0k | 0.0k / 4.2k / 236.8k | $0.19 |
| 11-05 | green | implementer | 1 | 1 | 5 | 30.9k | 141.1k | 0.0k / 1.8k / 139.3k | $0.12 |
| 11-05 | green | implementer | 2 | 1 | 4 | 30.0k | 117.1k | 0.0k / 2.4k / 114.7k | $0.12 |
| 11-05 | green | implementer | 4 | 1 | 22 | 61.9k | 1.01M | 0.0k / 0.3k / 1.01M | $0.00 |
| 11-06 | green | implementer | 1 | 1 | 8 | 39.6k | 287.1k | 0.0k / 3.1k / 284.0k | $0.18 |
| 11-07 | green | implementer | 1 | 1 | 5 | 36.0k | 158.7k | 0.0k / 3.3k / 155.4k | $0.16 |
| 11-08 | green | implementer | 1 | 1 | 12 | 42.2k | 435.9k | 0.0k / 5.1k / 430.8k | $0.23 |
| review | spec/11-01 | spec-reviewer | — | 1 | 5 | 34.7k | 142.6k | 0.0k / 2.0k / 140.6k | $0.14 |
| review | spec/11-02 | spec-reviewer | — | 1 | 4 | 25.0k | 91.2k | 0.0k / 1.2k / 90.1k | $0.09 |
| review | spec/11-03 | spec-reviewer | — | 1 | 3 | 20.6k | 60.5k | 0.0k / 0.7k / 59.8k | $0.07 |
| review | spec/11-04 | spec-reviewer | — | 1 | 3 | 22.8k | 66.1k | 0.0k / 0.9k / 65.2k | $0.08 |
| review | spec/11-05 | spec-reviewer | — | 1 | 5 | 54.7k | 231.4k | 0.0k / 2.0k / 229.4k | $0.23 |
| review | spec/11-06 | spec-reviewer | — | 1 | 3 | 32.6k | 76.1k | 0.0k / 1.3k / 74.8k | $0.12 |
| review | spec/11-07 | spec-reviewer | — | 1 | 5 | 25.0k | 109.1k | 0.0k / 1.3k / 107.7k | $0.09 |
| review | spec/11-08 | spec-reviewer | — | 1 | 4 | 24.5k | 89.2k | 0.0k / 1.1k / 88.1k | $0.09 |
| review | quality/B1 | quality-reviewer | — | 1 | 9 | 43.3k | 354.8k | 0.0k / 3.2k / 351.6k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 6 | 39.9k | 225.3k | 0.0k / 2.1k / 223.3k | $0.17 |
| review | quality/B3 | quality-reviewer | — | 1 | 2 | 18.6k | 37.1k | 0.0k / 0.5k / 36.6k | $0.05 |

**Per role:** implementer 2.95M ($1.47) · spec-reviewer 866.1k ($0.91) · quality-reviewer 617.3k ($0.44)

**Chain total:** 4.44M tokens · $2.82 (notional on the Max plan) · 21 agent runs ·
active 0h 23m · halted 0h 8m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 11-01/green | implementer | sonnet low | 1 | 1 | success | 7 | 164715 | 37.2k | 0.4 |
| 11-02/green | implementer | sonnet low | 1 | 1 | success | 18 | 208337 | 39.1k | 0.5 |
| 11-03/green | implementer | sonnet low | 1 | 1 | success | 11 | 183920 | 33.2k | 0.4 |
| 11-04/green | implementer | sonnet low | 1 | 1 | success | 22 | 240972 | 38.9k | 0.6 |
| 11-05/green | implementer | sonnet low | 1 | 1 | success | 7 | 141098 | 30.9k | 0.3 |
| 11-05/green | implementer | sonnet medium | 2 | 2 | success | 5 | 117143 | 30.0k | 0.4 |
| 11-05/green | implementer | opus medium | 4 | 3 | budget_exceeded | 22 | 1014694 | 61.9k | 0.0 |
| 11-06/green | implementer | sonnet low | 1 | 1 | success | 11 | 287094 | 39.6k | 0.5 |
| 11-07/green | implementer | sonnet low | 1 | 1 | success | 18 | 158683 | 36.0k | 0.5 |
| 11-08/green | implementer | sonnet low | 1 | 1 | success | 25 | 435871 | 42.2k | 0.9 |
| review/spec/11-01 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 142595 | 34.7k | 0.3 |
| review/spec/11-02 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 91215 | 25.0k | 0.2 |
| review/spec/11-03 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 60508 | 20.6k | 0.1 |
| review/spec/11-04 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 66072 | 22.8k | 0.1 |
| review/spec/11-05 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 231366 | 54.7k | 0.3 |
| review/spec/11-06 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 76114 | 32.6k | 0.2 |
| review/spec/11-07 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 109086 | 25.0k | 0.2 |
| review/spec/11-08 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 89151 | 24.5k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 354831 | 43.3k | 0.4 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 225350 | 39.9k | 0.3 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 3 | 37107 | 18.6k | 0.1 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 11 | 3 | 0.8 | 0.1 |  |  |
| polish | 8 | 0 | 1.1 | 0.3 |  |  |
| check | 8 | 0 | 0.9 | 0.5 |  |  |
| chain-gate | 1 | 0 | 5.9 | 5.9 | 26 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 0 | 0 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 11-05 | green | 3 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/workflow_git_test.dart test/self_hosting_paths_test.dart test/check_gate_test.dart |  |
| halt | 11-05/green |  | 1 | stuck: the gate failed the same way 3 times |  |
