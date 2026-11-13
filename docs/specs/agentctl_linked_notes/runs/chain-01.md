---
tags: [chain-run]
topic: agentctl_linked_notes
chain: "01"
finished: 2026-10-30
cost_usd: 5.14
tokens_m: 5.73
tokens: 5726282
tokens_input: 422
tokens_output: 130807
tokens_cache_read: 4631771
tokens_cache_write: 963282
agent_runs: 38
opus_cost_usd: 0.24
review_cost_usd: 2.06
gate_failures: 6
halts: 1
max_rung: 2
runs: 3
active_minutes: 47.3
halted_minutes: 1820.5
slept_minutes: 0.0
gate_minutes: 21.7
deferred_findings: 0
overrides: 0
---
# Chain 01 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 01-01 | red | test-writer | 2 | 1 | 13 | 44.7k | 460.7k | 0.0k / 10.2k / 450.5k | $0.32 |
| 01-01 | green | implementer | 1 | 1 | 10 | 41.7k | 360.9k | 0.0k / 4.7k / 356.2k | $0.25 |
| 01-02 | red | test-writer | 2 | 1 | 6 | 34.3k | 183.2k | 0.0k / 4.5k / 178.8k | $0.16 |
| 01-02 | green | implementer | 1 | 1 | 3 | 31.9k | 91.7k | 0.0k / 1.6k / 90.2k | $0.12 |
| 01-03 | red | test-writer | 2 | 1 | 6 | 39.8k | 204.1k | 0.0k / 5.4k / 198.7k | $0.20 |
| 01-03 | green | implementer | 1 | 1 | 6 | 37.7k | 208.8k | 0.0k / 3.2k / 205.6k | $0.17 |
| 01-04 | red | test-writer | 2 | 1 | 7 | 34.5k | 217.6k | 0.0k / 4.5k / 213.0k | $0.17 |
| 01-04 | green | implementer | 1 | 1 | 6 | 33.6k | 181.8k | 0.0k / 2.6k / 179.3k | $0.14 |
| 01-05 | red | test-writer | 2 | 1 | 7 | 34.5k | 214.0k | 0.0k / 4.6k / 209.4k | $0.17 |
| 01-05 | green | implementer | 1 | 2 | 5 | 32.0k | 147.0k | 0.0k / 2.9k / 144.1k | $0.22 |
| 01-05 | green/arbiter | arbiter | — | 1 | 3 | 21.4k | 59.6k | 0.0k / 1.2k / 58.4k | $0.10 |
| 01-05 | green/red-fix | test-writer | 2 | 1 | 3 | 28.9k | 80.9k | 0.0k / 0.8k / 80.1k | $0.10 |
| 01-06 | red | test-writer | 2 | 1 | 9 | 41.9k | 325.2k | 0.0k / 5.6k / 319.6k | $0.22 |
| 01-06 | green | implementer | 1 | 1 | 8 | 38.7k | 289.0k | 0.0k / 3.7k / 285.2k | $0.19 |
| 01-07 | green | implementer | 1 | 1 | 5 | 30.0k | 143.2k | 0.0k / 1.3k / 141.9k | $0.11 |
| chain-gate | agentctl | fixer | 1 | 1 | 3 | 24.1k | 71.5k | 0.0k / 0.7k / 70.7k | $0.09 |
| chain-gate |  | fixer | 1 | 1 | 5 | 25.9k | 127.0k | 0.0k / 1.2k / 125.8k | $0.10 |
| chain-gate |  | fixer | 4 | 1 | 3 | 24.9k | 75.0k | 0.0k / 1.4k / 73.6k | $0.24 |
| review | spec/01-01 | spec-reviewer | — | 1 | 6 | 32.9k | 165.3k | 0.0k / 1.8k / 163.5k | $0.16 |
| review | spec/01-02 | spec-reviewer | — | 1 | 5 | 27.4k | 121.9k | 0.0k / 1.9k / 120.0k | $0.11 |
| review | spec/01-03 | spec-reviewer | — | 1 | 4 | 25.6k | 92.6k | 0.0k / 1.3k / 91.3k | $0.09 |
| review | spec/01-04 | spec-reviewer | — | 1 | 4 | 29.0k | 97.3k | 0.0k / 1.3k / 95.9k | $0.11 |
| review | spec/01-05 | spec-reviewer | — | 1 | 4 | 27.3k | 95.7k | 0.0k / 2.6k / 93.1k | $0.12 |
| review | spec/01-06 | spec-reviewer | — | 1 | 7 | 32.9k | 197.3k | 0.0k / 3.1k / 194.3k | $0.15 |
| review | spec/01-07 | spec-reviewer | — | 1 | 4 | 23.2k | 78.8k | 0.0k / 0.7k / 78.2k | $0.08 |
| review | quality/B1 | quality-reviewer | — | 1 | 7 | 47.8k | 262.8k | 0.0k / 4.1k / 258.6k | $0.23 |
| review | quality/B2 | quality-reviewer | — | 1 | 6 | 43.1k | 238.4k | 0.0k / 4.7k / 233.7k | $0.21 |
| review | quality/B1-skeptic | skeptic | — | 1 | 3 | 34.7k | 97.5k | 0.0k / 1.0k / 96.5k | $0.15 |
| review | quality/B2-skeptic | skeptic | — | 1 | 3 | 37.0k | 104.1k | 0.0k / 1.4k / 102.7k | $0.14 |
| review | quality/Q1-fix | fixer | 1 | 1 | 4 | 28.1k | 107.7k | 0.0k / 1.0k / 106.7k | $0.13 |
| review | quality/Q2-fix | fixer | 1 | 1 | 6 | 30.0k | 167.4k | 0.0k / 1.7k / 165.7k | $0.12 |
| review | quality/Q3-fix | fixer | 1 | 1 | 5 | 27.4k | 128.8k | 0.0k / 1.9k / 126.9k | $0.11 |
| review | quality/gate | fixer | 1 | 1 | 8 | 32.1k | 224.9k | 0.0k / 1.9k / 223.0k | $0.14 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 10.5k | 11.9k | 0.0k / 1.4k / 10.5k | $0.00 |
| wrapup | lessons-merge | scribe | — | 3 | 3 | 22.1k | 92.4k | 0.0k / 39.1k / 53.3k | $0.03 |

**Per role:** test-writer 1.69M ($1.33) · implementer 1.42M ($1.19) · arbiter 59.6k ($0.10) · fixer 902.3k ($0.92) · spec-reviewer 849.0k ($0.82) · quality-reviewer 501.2k ($0.45) · skeptic 201.6k ($0.30) · lesson-scribe 11.9k ($0.00) · scribe 92.4k ($0.03)

**Chain total:** 5.73M tokens · $5.14 (notional on the Max plan) · 38 agent runs ·
active 0h 47m · halted 30h 20m · slept on usage limits 0h 0m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 01-01/red | test-writer | sonnet medium | 2 | 1 | success | 17 | 460746 | 44.7k | 1.4 |
| 01-01/green | implementer | sonnet low | 1 | 1 | success | 13 | 360911 | 41.7k | 0.7 |
| 01-02/red | test-writer | sonnet medium | 2 | 1 | success | 8 | 183228 | 34.3k | 0.5 |
| 01-02/green | implementer | sonnet low | 1 | 1 | success | 5 | 91740 | 31.9k | 0.3 |
| 01-03/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 204119 | 39.8k | 0.7 |
| 01-03/green | implementer | sonnet low | 1 | 1 | success | 10 | 208850 | 37.7k | 0.4 |
| 01-04/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 217584 | 34.5k | 0.5 |
| 01-04/green | implementer | sonnet low | 1 | 1 | success | 7 | 181842 | 33.6k | 0.4 |
| 01-05/red | test-writer | sonnet medium | 2 | 1 | success | 9 | 214037 | 34.5k | 0.7 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 6 | 91284 | 32.0k | 0.4 |
| 01-05/green/arbiter | arbiter | sonnet high | 0 | 1 | success | 4 | 59640 | 21.4k | 0.2 |
| 01-05/green/red-fix | test-writer | sonnet medium | 2 | 1 | success | 5 | 80938 | 28.9k | 0.2 |
| 01-05/green | implementer | sonnet low | 1 | 1 | success | 3 | 55715 | 27.9k | 0.1 |
| 01-06/red | test-writer | sonnet medium | 2 | 1 | success | 12 | 325228 | 41.9k | 0.7 |
| 01-06/green | implementer | sonnet low | 1 | 1 | success | 13 | 288952 | 38.7k | 0.6 |
| 01-07/green | implementer | sonnet low | 1 | 1 | success | 7 | 143180 | 30.0k | 0.3 |
| chain-gate/agentctl | fixer | sonnet low | 1 | 1 | success | 4 | 71471 | 24.1k | 0.1 |
| chain-gate | fixer | sonnet low | 1 | 1 | success | 6 | 126977 | 25.9k | 0.3 |
| chain-gate | fixer | opus medium | 4 | 2 | success | 4 | 75037 | 24.9k | 0.3 |
| review/spec/01-01 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 165313 | 32.9k | 0.5 |
| review/spec/01-02 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 121873 | 27.4k | 0.5 |
| review/spec/01-03 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 92647 | 25.6k | 0.4 |
| review/spec/01-04 | spec-reviewer | sonnet high | 0 | 1 | success | 6 | 97267 | 29.0k | 0.3 |
| review/spec/01-05 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 95708 | 27.3k | 0.5 |
| review/spec/01-06 | spec-reviewer | sonnet high | 0 | 1 | success | 16 | 197341 | 32.9k | 0.7 |
| review/spec/01-07 | spec-reviewer | sonnet high | 0 | 1 | success | 5 | 78828 | 23.2k | 0.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 262783 | 47.8k | 0.8 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 238386 | 43.1k | 0.8 |
| review/quality/B1-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 97479 | 34.7k | 0.3 |
| review/quality/B2-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 104133 | 37.0k | 0.2 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 6 | 107729 | 28.1k | 0.7 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 9 | 167393 | 30.0k | 0.4 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 8 | 128771 | 27.4k | 0.3 |
| review/quality/gate | fixer | sonnet low | 1 | 1 | success | 10 | 224890 | 32.1k | 0.8 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 11905 | 10.5k | 0.1 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 23385 | 14.0k | 0.5 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 29010 | 17.2k | 0.6 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 39962 | 22.1k | 1.0 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| red | 7 | 0 | 0.0 | 0.0 |  |  |
| green | 7 | 0 | 0.3 | 0.1 |  |  |
| polish | 7 | 0 | 0.6 | 0.1 |  |  |
| check | 7 | 0 | 0.0 | 0.0 |  |  |
| t | 1 | 1 | 0.0 | 0.0 |  |  |
| chain-gate | 7 | 5 | 20.7 | 8.3 | 31 | 144 |
| quick | 4 | 0 | 0.1 | 0.0 |  |  |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 0 | 0 | 0 | 0 |
| quality | 3 | 0 | 3 | 0 |

## Disputes

| Step | Ruling |
| --- | --- |
| 01-05 | test_wrong |

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 01-05/green/arbiter | t | 1 | 5 passed, 1 failed |  |
| gate | chain | chain-gate | 4 | failed: test |  |
| gate | review/quality/gate | chain-gate | 1 | failed: test, format |  |
| halt | chain-gate |  | 1 | stuck: the gate failed the same way 3 times |  |
