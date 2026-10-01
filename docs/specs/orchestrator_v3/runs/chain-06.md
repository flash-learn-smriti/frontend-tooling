---
tags: [chain-run]
topic: orchestrator_v3
chain: "06"
finished: 2026-09-30
cost_usd: 2.62
tokens_m: 2.78
agent_runs: 10
opus_cost_usd: 0.61
review_cost_usd: 1.10
gate_failures: 2
halts: 0
max_rung: 1
---
# Chain 06 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Tokens | Cost (list) |
| --- | --- | --- | --- | ---: | ---: |
| 06-01 | red | test-writer | 1 | 298.8k | $0.26 |
| 06-02 | red | test-writer | 1 | 484.4k | $0.41 |
| goal | G11 | fixer | 1 | 56.9k | $0.06 |
| 06-03 | red | test-writer | 1 | 704.6k | $0.53 |
| 06-04 | red | test-writer | 1 | 169.0k | $0.15 |
| goal | G12 | fixer | 1 | 52.0k | $0.09 |
| review | spec | spec-reviewer | — | 378.4k | $0.61 |
| review | quality | quality-reviewer | — | 460.3k | $0.32 |
| review | quality/Q1-skeptic | skeptic | — | 158.8k | $0.17 |
| wrapup | narrative | scribe | — | 12.7k | $0.01 |

**Per role:** test-writer 1.66M ($1.36) · fixer 108.9k ($0.16) · spec-reviewer 378.4k ($0.61) · quality-reviewer 460.3k ($0.32) · skeptic 158.8k ($0.17) · scribe 12.7k ($0.01)

**Chain total:** 2.78M tokens · $2.62 (notional on the Max plan) · 10 agent runs ·
wall clock 0h 23m (first to last ledger record) · slept on usage limits 0h 0m


## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | G11 | goal | 1 | failed: test, lint |  |
| gate | G12 | goal | 1 | failed: test, lint |  |
