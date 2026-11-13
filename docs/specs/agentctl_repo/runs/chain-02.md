---
tags: [chain-run]
topic: agentctl_repo
chain: "02"
finished: 2026-10-08
cost_usd: 3.01
tokens_m: 5.76
tokens: 5762045
tokens_input: 374
tokens_output: 49476
tokens_cache_read: 5011064
tokens_cache_write: 701131
agent_runs: 22
opus_cost_usd: 0.00
review_cost_usd: 1.42
gate_failures: 1
halts: 0
max_rung: 2
runs: 1
active_minutes: 330.1
halted_minutes: 0.0
slept_minutes: 0.0
gate_minutes: 108.2
deferred_findings: 0
overrides: 0
---
# Chain 02 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 02-01 | green | implementer | 1 | 2 | 34 | 38.6k | 1.04M | 0.1k / 0.4k / 1.04M | $0.00 |
| 02-02 | red | test-writer | 2 | 1 | 11 | 44.3k | 370.6k | 0.0k / 7.5k / 363.1k | $0.32 |
| 02-02 | green | implementer | 1 | 1 | 6 | 35.4k | 172.3k | 0.0k / 3.2k / 169.1k | $0.20 |
| 02-03 | red | test-writer | 2 | 1 | 14 | 47.7k | 513.1k | 0.0k / 0.2k / 512.9k | $0.00 |
| 02-03 | green | implementer | 1 | 2 | 12 | 36.7k | 338.4k | 0.0k / 5.9k / 332.5k | $0.25 |
| 02-04 | red | test-writer | 2 | 1 | 9 | 42.1k | 289.7k | 0.0k / 6.0k / 283.6k | $0.28 |
| 02-04 | green | implementer | 1 | 1 | 5 | 37.4k | 150.4k | 0.0k / 2.2k / 148.2k | $0.17 |
| 02-05 | red | test-writer | 2 | 2 | 17 | 43.4k | 593.7k | 0.0k / 2.2k / 591.5k | $0.21 |
| 02-05 | green | implementer | 1 | 1 | 5 | 35.7k | 152.0k | 0.0k / 3.1k / 148.9k | $0.17 |
| 02-06 | green | implementer | 1 | 1 | 12 | 53.9k | 505.7k | 0.0k / 0.2k / 505.5k | $0.00 |
| review | spec/02-01 | spec-reviewer | — | 1 | 4 | 17.8k | 70.0k | 0.0k / 0.8k / 69.1k | $0.09 |
| review | spec/02-02 | spec-reviewer | — | 1 | 7 | 31.8k | 169.3k | 0.0k / 1.8k / 167.5k | $0.15 |
| review | spec/02-03 | spec-reviewer | — | 1 | 8 | 31.1k | 198.8k | 0.0k / 2.0k / 196.8k | $0.15 |
| review | spec/02-04 | spec-reviewer | — | 1 | 7 | 35.3k | 192.6k | 0.0k / 1.9k / 190.6k | $0.17 |
| review | spec/02-05 | spec-reviewer | — | 1 | 9 | 28.1k | 211.2k | 0.0k / 2.2k / 209.0k | $0.14 |
| review | spec/02-06 | spec-reviewer | — | 1 | 6 | 29.8k | 159.0k | 0.0k / 2.0k / 157.0k | $0.14 |
| review | quality/B1 | quality-reviewer | — | 1 | 6 | 39.7k | 212.8k | 0.0k / 3.1k / 209.7k | $0.21 |
| review | quality/B2 | quality-reviewer | — | 1 | 10 | 34.5k | 292.8k | 0.0k / 3.3k / 289.4k | $0.20 |
| review | quality/B1-skeptic | skeptic | — | 1 | 4 | 36.0k | 132.9k | 0.0k / 1.4k / 131.4k | $0.18 |

**Per role:** implementer 2.36M ($0.79) · test-writer 1.77M ($0.80) · spec-reviewer 1.00M ($0.84) · quality-reviewer 505.6k ($0.40) · skeptic 132.9k ($0.18)

**Chain total:** 5.76M tokens · $3.01 (notional on the Max plan) · 22 agent runs ·
active 5h 30m · halted 0h 0m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 02-01/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 16 | 502469 | 38.6k | 0.0 |
| 02-01/green | implementer | sonnet low | 1 | 2 | budget_exceeded | 18 | 534315 | 38.3k | 0.0 |
| 02-02/red | test-writer | sonnet medium | 2 | 1 | success | 16 | 370649 | 44.3k | 1.5 |
| 02-02/green | implementer | sonnet low | 1 | 1 | success | 10 | 172276 | 35.4k | 1.1 |
| 02-03/red | test-writer | sonnet medium | 2 | 1 | budget_exceeded | 14 | 513139 | 47.7k | 0.0 |
| 02-03/green | implementer | sonnet low | 1 | 1 | timeout | 2 | 48526 | 27.7k | 0.0 |
| 02-03/green | implementer | sonnet low | 1 | 1 | success | 15 | 289836 | 36.7k | 2.0 |
| 02-04/red | test-writer | sonnet medium | 2 | 1 | success | 15 | 289705 | 42.1k | 1.2 |
| 02-04/green | implementer | sonnet low | 1 | 1 | success | 9 | 150440 | 37.4k | 0.8 |
| 02-05/red | test-writer | sonnet medium | 2 | 1 | timeout | 9 | 304840 | 42.7k | 0.0 |
| 02-05/red | test-writer | sonnet medium | 2 | 1 | success | 10 | 288847 | 43.4k | 3.4 |
| 02-05/green | implementer | sonnet low | 1 | 1 | success | 13 | 152000 | 35.7k | 0.5 |
| 02-06/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 12 | 505716 | 53.9k | 0.0 |
| review/spec/02-01 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 69971 | 17.8k | 0.2 |
| review/spec/02-02 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 169272 | 31.8k | 0.4 |
| review/spec/02-03 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 198799 | 31.1k | 0.4 |
| review/spec/02-04 | spec-reviewer | sonnet high | 0 | 1 | success | 11 | 192584 | 35.3k | 0.4 |
| review/spec/02-05 | spec-reviewer | sonnet high | 0 | 1 | success | 14 | 211184 | 28.1k | 0.4 |
| review/spec/02-06 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 159018 | 29.8k | 0.3 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 11 | 212807 | 39.7k | 0.4 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 18 | 292778 | 34.5k | 0.8 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 132874 | 36.0k | 0.4 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 7 | 1 | 0.9 | 0.3 |  |  |
| polish | 6 | 0 | 1.0 | 0.2 |  |  |
| check | 6 | 0 | 55.1 | 49.5 |  |  |
| red | 4 | 0 | 0.1 | 0.1 |  |  |
| chain-gate | 1 | 0 | 51.0 | 51.0 | 24 | 0 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 1 | 1 | 0 | 0 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 02-01 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/estimates_test.dart test/repo_retry_test.dart test/self_hosting_paths_test.dart test/workflow_git_test.dart |  |
