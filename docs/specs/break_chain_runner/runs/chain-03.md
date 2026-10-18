---
tags: [chain-run]
topic: break_chain_runner
chain: "03"
finished: 2026-10-18
cost_usd: 16.96
tokens_m: 20.40
tokens: 20396372
tokens_input: 1174
tokens_output: 266345
tokens_cache_read: 16585820
tokens_cache_write: 3543033
agent_runs: 123
opus_cost_usd: 0.00
review_cost_usd: 16.03
gate_failures: 13
halts: 0
max_rung: 2
runs: 4
active_minutes: 0.0
halted_minutes: 1115.8
slept_minutes: 312.2
gate_minutes: 37.9
deferred_findings: 4
overrides: 0
---
# Chain 03 run

Written by the chain wrap-up from the ledger. Across features: [[costs.base]] and [[failures.base]].

## Cost

| Step / unit | Phase | Role | Rung | Runs | Calls | Peak context | Tokens | Tokens (in / out / cache) | Cost (list) |
| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 03-01 | green | implementer | 1 | 2 | 30 | 82.3k | 1.39M | 0.1k / 2.0k / 1.39M | $0.16 |
| 03-02 | green | implementer | 1 | 2 | 26 | 58.5k | 1.16M | 0.1k / 1.1k / 1.16M | $0.11 |
| 03-03 | green | implementer | 1 | 1 | 9 | 40.1k | 314.1k | 0.0k / 3.6k / 310.5k | $0.19 |
| 03-04 | green | implementer | 1 | 2 | 30 | 61.2k | 1.26M | 0.1k / 1.8k / 1.26M | $0.14 |
| 03-05 | green | implementer | 1 | 1 | 15 | 51.5k | 631.4k | 0.0k / 6.1k / 625.3k | $0.29 |
| review | spec/03-01 | spec-reviewer | — | 1 | 6 | 43.8k | 251.2k | 0.0k / 2.5k / 248.8k | $0.19 |
| review | spec/03-02 | spec-reviewer | — | 4 | 30 | 70.8k | 1.30M | 0.1k / 15.3k / 1.29M | $0.94 |
| review | spec/03-03 | spec-reviewer | — | 1 | 4 | 31.9k | 110.4k | 0.0k / 2.2k / 108.1k | $0.13 |
| review | spec/03-04 | spec-reviewer | — | 1 | 4 | 42.3k | 156.9k | 0.0k / 2.7k / 154.2k | $0.18 |
| review | spec/03-05 | spec-reviewer | — | 1 | 6 | 38.1k | 193.3k | 0.0k / 2.4k / 190.8k | $0.17 |
| review | spec/03-02-skeptic | skeptic | — | 1 | 3 | 27.6k | 82.0k | 0.0k / 0.8k / 81.2k | $0.12 |
| review | spec/03-04-skeptic | skeptic | — | 1 | 2 | 34.2k | 68.2k | 0.0k / 0.5k / 67.7k | $0.12 |
| review | spec/S1-fix | fixer | 1 | 1 | 7 | 24.1k | 158.3k | 0.0k / 2.2k / 156.1k | $0.13 |
| review | spec/S1-fix | fixer | 2 | 1 | 2 | 27.3k | 54.9k | 0.0k / 0.9k / 54.0k | $0.09 |
| review | spec/S2-fix | fixer | 1 | 2 | 12 | 29.8k | 323.8k | 0.0k / 3.5k / 320.3k | $0.23 |
| review | quality/B1 | quality-reviewer | — | 1 | 3 | 21.8k | 63.4k | 0.0k / 0.9k / 62.4k | $0.08 |
| review | quality/B2 | quality-reviewer | — | 1 | 1 | 29.3k | 29.6k | 0.0k / 0.3k / 29.3k | $0.09 |
| review | quality/B3 | quality-reviewer | — | 1 | 1 | 23.1k | 23.6k | 0.0k / 0.5k / 23.1k | $0.07 |
| review | quality/B4 | quality-reviewer | — | 1 | 3 | 31.7k | 94.8k | 0.0k / 0.7k / 94.1k | $0.11 |
| review | quality/B5 | quality-reviewer | — | 1 | 4 | 54.1k | 205.1k | 0.0k / 0.8k / 204.2k | $0.21 |
| review | quality/B6 | quality-reviewer | — | 1 | 3 | 41.3k | 121.2k | 0.0k / 0.5k / 120.6k | $0.15 |
| review | quality/B7 | quality-reviewer | — | 1 | 3 | 41.1k | 122.2k | 0.0k / 0.7k / 121.5k | $0.15 |
| review | quality/B8 | quality-reviewer | — | 1 | 3 | 43.2k | 128.2k | 0.0k / 0.8k / 127.4k | $0.16 |
| review | quality/B9 | quality-reviewer | — | 1 | 1 | 32.6k | 33.5k | 0.0k / 0.9k / 32.6k | $0.11 |
| review | quality/B10 | quality-reviewer | — | 1 | 4 | 36.4k | 142.3k | 0.0k / 3.3k / 139.0k | $0.16 |
| review | quality/B11 | quality-reviewer | — | 1 | 4 | 36.4k | 139.6k | 0.0k / 2.9k / 136.8k | $0.16 |
| review | quality/B12 | quality-reviewer | — | 1 | 3 | 37.1k | 106.4k | 0.0k / 1.9k / 104.5k | $0.15 |
| review | quality/B13 | quality-reviewer | — | 1 | 4 | 39.6k | 141.7k | 0.0k / 2.3k / 139.4k | $0.16 |
| review | quality/B14 | quality-reviewer | — | 1 | 4 | 35.7k | 125.3k | 0.0k / 0.8k / 124.5k | $0.13 |
| review | quality/B15 | quality-reviewer | — | 1 | 3 | 26.5k | 73.3k | 0.0k / 0.4k / 72.9k | $0.09 |
| review | quality/B16 | quality-reviewer | — | 1 | 1 | 53.2k | 53.3k | 0.0k / 0.2k / 53.2k | $0.19 |
| review | quality/B17 | quality-reviewer | — | 1 | 1 | 54.7k | 54.9k | 0.0k / 0.2k / 54.7k | $0.19 |
| review | quality/B18 | quality-reviewer | — | 1 | 1 | 46.1k | 46.2k | 0.0k / 0.1k / 46.1k | $0.16 |
| review | quality/B19 | quality-reviewer | — | 1 | 1 | 38.6k | 38.9k | 0.0k / 0.2k / 38.6k | $0.13 |
| review | quality/B20 | quality-reviewer | — | 1 | 1 | 37.8k | 37.9k | 0.0k / 0.1k / 37.8k | $0.13 |
| review | quality/B21 | quality-reviewer | — | 1 | 1 | 46.6k | 46.7k | 0.0k / 0.1k / 46.6k | $0.16 |
| review | quality/B22 | quality-reviewer | — | 1 | 1 | 54.5k | 54.7k | 0.0k / 0.1k / 54.5k | $0.19 |
| review | quality/B23 | quality-reviewer | — | 1 | 1 | 30.8k | 30.9k | 0.0k / 0.1k / 30.8k | $0.10 |
| review | quality/B24 | quality-reviewer | — | 1 | 1 | 42.1k | 42.3k | 0.0k / 0.2k / 42.1k | $0.14 |
| review | quality/B25 | quality-reviewer | — | 1 | 1 | 52.0k | 52.1k | 0.0k / 0.1k / 52.0k | $0.18 |
| review | quality/B26 | quality-reviewer | — | 1 | 1 | 54.1k | 54.2k | 0.0k / 0.1k / 54.1k | $0.19 |
| review | quality/B27 | quality-reviewer | — | 1 | 1 | 35.5k | 35.6k | 0.0k / 0.1k / 35.5k | $0.12 |
| review | quality/B28 | quality-reviewer | — | 1 | 1 | 37.3k | 37.5k | 0.0k / 0.2k / 37.3k | $0.12 |
| review | quality/B29 | quality-reviewer | — | 1 | 1 | 38.6k | 38.8k | 0.0k / 0.2k / 38.6k | $0.13 |
| review | quality/B30 | quality-reviewer | — | 1 | 2 | 39.1k | 76.7k | 0.0k / 1.0k / 75.7k | $0.14 |
| review | quality/B31 | quality-reviewer | — | 1 | 5 | 26.9k | 118.4k | 0.0k / 2.5k / 115.9k | $0.11 |
| review | quality/B32 | quality-reviewer | — | 1 | 7 | 39.3k | 256.2k | 0.0k / 5.0k / 251.2k | $0.20 |
| review | quality/B33 | quality-reviewer | — | 1 | 6 | 47.2k | 231.4k | 0.0k / 3.7k / 227.8k | $0.22 |
| review | quality/B34 | quality-reviewer | — | 1 | 5 | 35.3k | 171.6k | 0.0k / 1.9k / 169.6k | $0.15 |
| review | quality/B35 | quality-reviewer | — | 1 | 7 | 49.1k | 299.5k | 0.0k / 6.1k / 293.4k | $0.26 |
| review | quality/B36 | quality-reviewer | — | 1 | 10 | 44.6k | 401.2k | 0.0k / 6.7k / 394.5k | $0.25 |
| review | quality/B37 | quality-reviewer | — | 1 | 8 | 47.6k | 323.6k | 0.0k / 4.3k / 319.3k | $0.23 |
| review | quality/B38 | quality-reviewer | — | 1 | 9 | 39.8k | 334.9k | 0.0k / 3.5k / 331.4k | $0.20 |
| review | quality/B39 | quality-reviewer | — | 1 | 7 | 44.1k | 261.4k | 0.0k / 5.4k / 256.0k | $0.22 |
| review | quality/B40 | quality-reviewer | — | 1 | 4 | 38.6k | 146.5k | 0.0k / 2.7k / 143.7k | $0.17 |
| review | quality/B41 | quality-reviewer | — | 1 | 4 | 36.6k | 140.9k | 0.0k / 3.6k / 137.3k | $0.17 |
| review | quality/B42 | quality-reviewer | — | 1 | 1 | 31.6k | 33.8k | 0.0k / 2.1k / 31.6k | $0.12 |
| review | quality/B43 | quality-reviewer | — | 1 | 5 | 38.8k | 178.6k | 0.0k / 3.1k / 175.4k | $0.17 |
| review | quality/B44 | quality-reviewer | — | 1 | 6 | 39.5k | 225.6k | 0.0k / 2.5k / 223.1k | $0.17 |
| review | quality/B45 | quality-reviewer | — | 1 | 7 | 41.9k | 259.5k | 0.0k / 4.6k / 254.8k | $0.21 |
| review | quality/B46 | quality-reviewer | — | 1 | 4 | 36.8k | 139.5k | 0.0k / 2.5k / 137.0k | $0.16 |
| review | quality/B47 | quality-reviewer | — | 1 | 3 | 31.3k | 93.5k | 0.0k / 2.1k / 91.3k | $0.13 |
| review | quality/B48 | quality-reviewer | — | 1 | 3 | 31.8k | 95.3k | 0.0k / 1.7k / 93.6k | $0.12 |
| review | quality/B49 | quality-reviewer | — | 1 | 8 | 34.8k | 220.1k | 0.0k / 3.5k / 216.6k | $0.17 |
| review | quality/B50 | quality-reviewer | — | 1 | 9 | 48.0k | 382.0k | 0.0k / 3.1k / 378.9k | $0.23 |
| review | quality/B51 | quality-reviewer | — | 1 | 7 | 45.5k | 267.7k | 0.0k / 3.2k / 264.5k | $0.21 |
| review | quality/B52 | quality-reviewer | — | 1 | 4 | 36.1k | 114.0k | 0.0k / 1.6k / 112.4k | $0.14 |
| review | quality/B53 | quality-reviewer | — | 1 | 6 | 45.5k | 244.0k | 0.0k / 1.9k / 242.1k | $0.19 |
| review | quality/B11-skeptic | skeptic | — | 1 | 1 | 30.6k | 31.3k | 0.0k / 0.6k / 30.6k | $0.10 |
| review | quality/B13-skeptic | skeptic | — | 1 | 3 | 32.4k | 95.1k | 0.0k / 0.9k / 94.3k | $0.12 |
| review | quality/B30-skeptic | skeptic | — | 1 | 2 | 35.3k | 70.9k | 0.0k / 0.5k / 70.4k | $0.12 |
| review | quality/B31-skeptic | skeptic | — | 1 | 4 | 22.7k | 83.1k | 0.0k / 1.3k / 81.8k | $0.08 |
| review | quality/B32-skeptic | skeptic | — | 1 | 3 | 31.8k | 95.4k | 0.0k / 1.1k / 94.3k | $0.12 |
| review | quality/B34-skeptic | skeptic | — | 1 | 3 | 32.8k | 94.3k | 0.0k / 0.8k / 93.5k | $0.12 |
| review | quality/B35-skeptic | skeptic | — | 1 | 4 | 35.6k | 134.2k | 0.0k / 1.2k / 133.0k | $0.14 |
| review | quality/B36-skeptic | skeptic | — | 1 | 4 | 35.6k | 134.3k | 0.0k / 2.3k / 131.9k | $0.15 |
| review | quality/B37-skeptic | skeptic | — | 1 | 4 | 32.8k | 127.6k | 0.0k / 1.9k / 125.6k | $0.13 |
| review | quality/B39-skeptic | skeptic | — | 1 | 5 | 33.8k | 163.8k | 0.0k / 2.1k / 161.6k | $0.14 |
| review | quality/B45-skeptic | skeptic | — | 1 | 4 | 34.6k | 131.2k | 0.0k / 1.7k / 129.5k | $0.14 |
| review | quality/B46-skeptic | skeptic | — | 1 | 3 | 31.5k | 94.2k | 0.0k / 1.1k / 93.1k | $0.12 |
| review | quality/B47-skeptic | skeptic | — | 1 | 3 | 29.1k | 87.2k | 0.0k / 1.0k / 86.2k | $0.11 |
| review | quality/B48-skeptic | skeptic | — | 1 | 5 | 32.6k | 156.3k | 0.0k / 1.4k / 154.9k | $0.13 |
| review | quality/B49-skeptic | skeptic | — | 1 | 2 | 20.4k | 40.7k | 0.0k / 0.4k / 40.3k | $0.06 |
| review | quality/B51-skeptic | skeptic | — | 1 | 2 | 34.8k | 63.2k | 0.0k / 0.6k / 62.5k | $0.12 |
| review | quality/Q1-fix | fixer | 1 | 1 | 6 | 26.0k | 143.1k | 0.0k / 1.4k / 141.7k | $0.10 |
| review | quality/Q2-fix | fixer | 1 | 1 | 6 | 29.7k | 150.6k | 0.0k / 4.6k / 146.1k | $0.15 |
| review | quality/Q2-fix | fixer | 2 | 1 | 2 | 23.9k | 48.3k | 0.0k / 0.9k / 47.3k | $0.08 |
| review | quality/Q3-fix | fixer | 1 | 1 | 3 | 20.5k | 61.4k | 0.0k / 0.7k / 60.7k | $0.06 |
| review | quality/Q4-fix | fixer | 1 | 1 | 5 | 30.1k | 138.6k | 0.0k / 3.4k / 135.2k | $0.14 |
| review | quality/Q4-fix | fixer | 2 | 1 | 1 | 23.3k | 24.1k | 0.0k / 0.8k / 23.3k | $0.07 |
| review | quality/Q5-fix | fixer | 1 | 1 | 4 | 23.9k | 89.1k | 0.0k / 1.0k / 88.1k | $0.08 |
| review | quality/Q7-fix | fixer | 1 | 1 | 7 | 27.1k | 173.4k | 0.0k / 2.4k / 171.0k | $0.12 |
| review | quality/Q8-fix | fixer | 1 | 1 | 3 | 20.9k | 62.6k | 0.0k / 1.1k / 61.5k | $0.07 |
| review | quality/Q9-fix | fixer | 1 | 1 | 9 | 34.8k | 262.0k | 0.0k / 6.7k / 255.3k | $0.20 |
| review | quality/Q10-fix | fixer | 1 | 1 | 2 | 20.4k | 40.9k | 0.0k / 0.5k / 40.3k | $0.06 |
| review | quality/Q11-fix | fixer | 1 | 1 | 6 | 26.4k | 146.3k | 0.0k / 1.7k / 144.6k | $0.11 |
| review | quality/Q12-fix | fixer | 1 | 1 | 4 | 27.9k | 103.1k | 0.0k / 2.7k / 100.4k | $0.12 |
| review | quality/Q13-fix | fixer | 1 | 1 | 5 | 25.6k | 115.5k | 0.0k / 3.4k / 112.1k | $0.12 |
| review | quality/Q14-fix | fixer | 1 | 1 | 3 | 20.8k | 61.9k | 0.0k / 0.7k / 61.2k | $0.07 |
| review | quality/Q15-fix | fixer | 1 | 1 | 13 | 37.5k | 390.7k | 0.0k / 3.8k / 386.8k | $0.19 |
| review | quality/Q16-fix | fixer | 1 | 1 | 2 | 20.3k | 40.9k | 0.0k / 0.6k / 40.3k | $0.06 |
| review | quality/Q17-fix | fixer | 1 | 2 | 9 | 24.6k | 182.7k | 0.0k / 2.3k / 180.4k | $0.20 |
| review | quality/Q18-fix | fixer | 1 | 1 | 16 | 54.8k | 634.4k | 0.0k / 14.5k / 619.9k | $0.39 |
| review | quality/Q20-fix | fixer | 1 | 1 | 6 | 24.4k | 135.7k | 0.0k / 2.0k / 133.7k | $0.10 |
| review | quality/Q20-fix | fixer | 2 | 1 | 3 | 24.0k | 69.5k | 0.0k / 1.0k / 68.6k | $0.08 |
| review | quality/Q21-fix | fixer | 1 | 1 | 4 | 21.6k | 84.1k | 0.0k / 0.8k / 83.3k | $0.07 |
| review | quality/Q23-fix | fixer | 1 | 1 | 4 | 23.8k | 91.1k | 0.0k / 1.1k / 90.0k | $0.08 |
| review | quality/Q24-fix | fixer | 1 | 1 | 6 | 26.7k | 148.4k | 0.0k / 2.3k / 146.1k | $0.11 |
| review | quality/Q25-fix | fixer | 1 | 1 | 4 | 23.8k | 91.3k | 0.0k / 1.2k / 90.1k | $0.09 |
| review | quality/Q26-fix | fixer | 1 | 1 | 12 | 34.3k | 346.2k | 0.0k / 3.4k / 342.7k | $0.17 |
| review | quality/Q27-fix | fixer | 1 | 1 | 5 | 34.5k | 156.6k | 0.0k / 2.1k / 154.5k | $0.14 |
| review | quality/gate | fixer | 1 | 1 | 3 | 21.0k | 62.7k | 0.0k / 0.6k / 62.2k | $0.07 |
| wrapup | lessons | lesson-scribe | — | 1 | 1 | 15.4k | 19.4k | 0.0k / 4.0k / 15.4k | $0.01 |
| wrapup | lessons-merge | scribe | — | 2 | 2 | 19.4k | 68.5k | 0.0k / 30.1k / 38.4k | $0.02 |

**Per role:** implementer 4.76M ($0.90) · spec-reviewer 2.01M ($1.61) · skeptic 1.75M ($2.17) · fixer 4.59M ($3.76) · quality-reviewer 7.19M ($8.49) · lesson-scribe 19.4k ($0.01) · scribe 68.5k ($0.02)

**Chain total:** 20.40M tokens · $16.96 (notional on the Max plan) · 123 agent runs ·
active 0h 0m · halted 18h 35m · slept on usage limits 5h 12m (all runs)


## Launches

| Key | Role | Model | Rung | Attempt | Subtype | Turns | Tokens | Peak context | Minutes |
| --- | --- | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 03-01/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 21 | 1080416 | 82.3k | 0.0 |
| 03-01/green | implementer | sonnet low | 1 | 2 | success | 11 | 312121 | 36.5k | 0.7 |
| 03-02/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 22 | 1043082 | 58.5k | 0.0 |
| 03-02/green | implementer | sonnet low | 1 | 2 | success | 5 | 116832 | 30.3k | 0.3 |
| 03-03/green | implementer | sonnet low | 1 | 1 | success | 10 | 314096 | 40.1k | 0.6 |
| 03-04/green | implementer | sonnet low | 1 | 1 | budget_exceeded | 23 | 1042518 | 61.2k | 0.0 |
| 03-04/green | implementer | sonnet low | 1 | 2 | success | 9 | 220241 | 33.6k | 0.4 |
| 03-05/green | implementer | sonnet low | 1 | 1 | success | 22 | 631410 | 51.5k | 1.0 |
| review/spec/03-01 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 251242 | 43.8k | 0.3 |
| review/spec/03-02 | spec-reviewer | sonnet high | 0 | 1 | success | 2 | 34674 | 34.1k | 0.1 |
| review/spec/03-02 | spec-reviewer | sonnet high | 0 | 1 | success | 8 | 149562 | 40.3k | 0.4 |
| review/spec/03-02 | spec-reviewer | sonnet high | 0 | 1 | success | 12 | 272179 | 42.8k | 0.5 |
| review/spec/03-02 | spec-reviewer | sonnet high | 0 | 1 | success | 30 | 844180 | 70.8k | 1.2 |
| review/spec/03-03 | spec-reviewer | sonnet high | 0 | 1 | success | 9 | 110354 | 31.9k | 0.3 |
| review/spec/03-04 | spec-reviewer | sonnet high | 0 | 1 | success | 7 | 156860 | 42.3k | 0.4 |
| review/spec/03-05 | spec-reviewer | sonnet high | 0 | 1 | success | 10 | 193255 | 38.1k | 0.3 |
| review/spec/03-02-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 82048 | 27.6k | 0.1 |
| review/spec/03-04-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 68221 | 34.2k | 0.1 |
| review/spec/S1-fix | fixer | sonnet low | 1 | 1 | success | 9 | 158268 | 24.1k | 1.4 |
| review/spec/S1-fix | fixer | sonnet medium | 2 | 2 | success | 3 | 54893 | 27.3k | 1.1 |
| review/spec/S2-fix | fixer | sonnet low | 1 | 1 | success | 10 | 241367 | 29.8k | 2.3 |
| review/spec/S2-fix | fixer | sonnet low | 1 | 2 | success | 4 | 82400 | 27.6k | 1.2 |
| review/quality/B1 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 63381 | 21.8k | 0.1 |
| review/quality/B2 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 29587 | 29.3k | 0.1 |
| review/quality/B3 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 23604 | 23.1k | 0.1 |
| review/quality/B4 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 94754 | 31.7k | 0.1 |
| review/quality/B5 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 205072 | 54.1k | 0.1 |
| review/quality/B6 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 121194 | 41.3k | 0.1 |
| review/quality/B7 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 122188 | 41.1k | 0.2 |
| review/quality/B8 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 128239 | 43.2k | 0.1 |
| review/quality/B9 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 33531 | 32.6k | 0.1 |
| review/quality/B10 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 142281 | 36.4k | 0.4 |
| review/quality/B11 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 139648 | 36.4k | 0.4 |
| review/quality/B12 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 106386 | 37.1k | 0.3 |
| review/quality/B13 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 141656 | 39.6k | 0.3 |
| review/quality/B14 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 125291 | 35.7k | 0.1 |
| review/quality/B15 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 73289 | 26.5k | 0.1 |
| review/quality/B16 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 53325 | 53.2k | 0.1 |
| review/quality/B17 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 54933 | 54.7k | 0.1 |
| review/quality/B18 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 46248 | 46.1k | 0.1 |
| review/quality/B19 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 38851 | 38.6k | 0.1 |
| review/quality/B20 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 37907 | 37.8k | 0.0 |
| review/quality/B21 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 46663 | 46.6k | 0.0 |
| review/quality/B22 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 54693 | 54.5k | 0.1 |
| review/quality/B23 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 30883 | 30.8k | 0.0 |
| review/quality/B24 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 42283 | 42.1k | 0.1 |
| review/quality/B25 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 52138 | 52.0k | 0.1 |
| review/quality/B26 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 54216 | 54.1k | 0.0 |
| review/quality/B27 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 35628 | 35.5k | 0.0 |
| review/quality/B28 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 37480 | 37.3k | 0.0 |
| review/quality/B29 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 38825 | 38.6k | 0.1 |
| review/quality/B30 | quality-reviewer | sonnet high | 0 | 1 | success | 3 | 76696 | 39.1k | 0.1 |
| review/quality/B31 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 118368 | 26.9k | 0.3 |
| review/quality/B32 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 256233 | 39.3k | 0.7 |
| review/quality/B33 | quality-reviewer | sonnet high | 0 | 1 | success | 13 | 231444 | 47.2k | 0.5 |
| review/quality/B34 | quality-reviewer | sonnet high | 0 | 1 | success | 8 | 171567 | 35.3k | 0.3 |
| review/quality/B35 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 299485 | 49.1k | 0.8 |
| review/quality/B36 | quality-reviewer | sonnet high | 0 | 1 | success | 18 | 401248 | 44.6k | 0.9 |
| review/quality/B37 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 323606 | 47.6k | 0.6 |
| review/quality/B38 | quality-reviewer | sonnet high | 0 | 1 | success | 15 | 334893 | 39.8k | 0.5 |
| review/quality/B39 | quality-reviewer | sonnet high | 0 | 1 | success | 16 | 261360 | 44.1k | 0.7 |
| review/quality/B40 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 146489 | 38.6k | 0.4 |
| review/quality/B41 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 140927 | 36.6k | 0.5 |
| review/quality/B42 | quality-reviewer | sonnet high | 0 | 1 | success | 2 | 33756 | 31.6k | 0.3 |
| review/quality/B43 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 178601 | 38.8k | 0.4 |
| review/quality/B44 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 225610 | 39.5k | 0.3 |
| review/quality/B45 | quality-reviewer | sonnet high | 0 | 1 | success | 14 | 259461 | 41.9k | 0.6 |
| review/quality/B46 | quality-reviewer | sonnet high | 0 | 1 | success | 7 | 139519 | 36.8k | 0.3 |
| review/quality/B47 | quality-reviewer | sonnet high | 0 | 1 | success | 5 | 93473 | 31.3k | 0.3 |
| review/quality/B48 | quality-reviewer | sonnet high | 0 | 1 | success | 4 | 95347 | 31.8k | 0.3 |
| review/quality/B49 | quality-reviewer | sonnet high | 0 | 1 | success | 19 | 220137 | 34.8k | 0.5 |
| review/quality/B50 | quality-reviewer | sonnet high | 0 | 1 | success | 15 | 382038 | 48.0k | 0.5 |
| review/quality/B51 | quality-reviewer | sonnet high | 0 | 1 | success | 9 | 267739 | 45.5k | 0.5 |
| review/quality/B52 | quality-reviewer | sonnet high | 0 | 1 | success | 6 | 114040 | 36.1k | 0.3 |
| review/quality/B53 | quality-reviewer | sonnet high | 0 | 1 | success | 10 | 244041 | 45.5k | 0.3 |
| review/quality/B11-skeptic | skeptic | sonnet medium | 0 | 1 | success | 2 | 31253 | 30.6k | 0.1 |
| review/quality/B13-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 95138 | 32.4k | 0.1 |
| review/quality/B30-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 70880 | 35.3k | 0.1 |
| review/quality/B31-skeptic | skeptic | sonnet medium | 0 | 1 | success | 6 | 83081 | 22.7k | 0.2 |
| review/quality/B32-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 95425 | 31.8k | 0.2 |
| review/quality/B34-skeptic | skeptic | sonnet medium | 0 | 1 | success | 5 | 94323 | 32.8k | 0.1 |
| review/quality/B35-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 134211 | 35.6k | 0.2 |
| review/quality/B36-skeptic | skeptic | sonnet medium | 0 | 1 | success | 9 | 134258 | 35.6k | 0.3 |
| review/quality/B37-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 127579 | 32.8k | 0.3 |
| review/quality/B39-skeptic | skeptic | sonnet medium | 0 | 1 | success | 8 | 163796 | 33.8k | 0.3 |
| review/quality/B45-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 131233 | 34.6k | 0.3 |
| review/quality/B46-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 94215 | 31.5k | 0.2 |
| review/quality/B47-skeptic | skeptic | sonnet medium | 0 | 1 | success | 4 | 87181 | 29.1k | 0.2 |
| review/quality/B48-skeptic | skeptic | sonnet medium | 0 | 1 | success | 7 | 156308 | 32.6k | 0.2 |
| review/quality/B49-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 40741 | 20.4k | 0.1 |
| review/quality/B51-skeptic | skeptic | sonnet medium | 0 | 1 | success | 3 | 63168 | 34.8k | 0.1 |
| review/quality/Q1-fix | fixer | sonnet low | 1 | 1 | success | 7 | 143120 | 26.0k | 0.6 |
| review/quality/Q2-fix | fixer | sonnet low | 1 | 1 | success | 11 | 150646 | 29.7k | 1.4 |
| review/quality/Q2-fix | fixer | sonnet medium | 2 | 2 | success | 3 | 48266 | 23.9k | 0.3 |
| review/quality/Q3-fix | fixer | sonnet low | 1 | 1 | success | 4 | 61367 | 20.5k | 0.1 |
| review/quality/Q4-fix | fixer | sonnet low | 1 | 1 | success | 10 | 138646 | 30.1k | 1.1 |
| review/quality/Q4-fix | fixer | sonnet medium | 2 | 2 | success | 2 | 24122 | 23.3k | 0.1 |
| review/quality/Q5-fix | fixer | sonnet low | 1 | 1 | success | 6 | 89104 | 23.9k | 0.6 |
| review/quality/Q7-fix | fixer | sonnet low | 1 | 1 | success | 9 | 173366 | 27.1k | 0.7 |
| review/quality/Q8-fix | fixer | sonnet low | 1 | 1 | success | 4 | 62612 | 20.9k | 0.2 |
| review/quality/Q9-fix | fixer | sonnet low | 1 | 1 | success | 19 | 261972 | 34.8k | 1.5 |
| review/quality/Q10-fix | fixer | sonnet low | 1 | 1 | success | 3 | 40851 | 20.4k | 0.1 |
| review/quality/Q11-fix | fixer | sonnet low | 1 | 1 | success | 10 | 146325 | 26.4k | 0.8 |
| review/quality/Q12-fix | fixer | sonnet low | 1 | 1 | success | 8 | 103095 | 27.9k | 0.7 |
| review/quality/Q13-fix | fixer | sonnet low | 1 | 1 | success | 11 | 115506 | 25.6k | 0.8 |
| review/quality/Q14-fix | fixer | sonnet low | 1 | 1 | success | 4 | 61886 | 20.8k | 0.1 |
| review/quality/Q15-fix | fixer | sonnet low | 1 | 1 | success | 15 | 390657 | 37.5k | 1.0 |
| review/quality/Q16-fix | fixer | sonnet low | 1 | 1 | success | 3 | 40897 | 20.3k | 0.1 |
| review/quality/Q17-fix | fixer | sonnet low | 1 | 1 | success | 5 | 43543 | 22.9k | 0.1 |
| review/quality/Q17-fix | fixer | sonnet low | 1 | 1 | success | 8 | 139190 | 24.6k | 0.7 |
| review/quality/Q18-fix | fixer | sonnet low | 1 | 1 | success | 43 | 634390 | 54.8k | 2.9 |
| review/quality/Q20-fix | fixer | sonnet low | 1 | 1 | success | 8 | 135732 | 24.4k | 0.5 |
| review/quality/Q20-fix | fixer | sonnet medium | 2 | 2 | success | 5 | 69540 | 24.0k | 0.3 |
| review/quality/Q21-fix | fixer | sonnet low | 1 | 1 | success | 5 | 84076 | 21.6k | 0.4 |
| review/quality/Q23-fix | fixer | sonnet low | 1 | 1 | success | 7 | 91055 | 23.8k | 0.5 |
| review/quality/Q24-fix | fixer | sonnet low | 1 | 1 | success | 8 | 148391 | 26.7k | 0.6 |
| review/quality/Q25-fix | fixer | sonnet low | 1 | 1 | success | 6 | 91334 | 23.8k | 0.2 |
| review/quality/Q26-fix | fixer | sonnet low | 1 | 1 | success | 15 | 346151 | 34.3k | 5.9 |
| review/quality/Q27-fix | fixer | sonnet low | 1 | 1 | success | 9 | 156621 | 34.5k | 0.7 |
| review/quality/gate | fixer | sonnet low | 1 | 1 | success | 4 | 62743 | 21.0k | 0.4 |
| wrapup/lessons | lesson-scribe | haiku low | 0 | 1 | success | 2 | 19400 | 15.4k | 0.3 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 34417 | 19.0k | 0.9 |
| wrapup/lessons-merge | scribe | haiku low | 0 | 1 | success | 2 | 34090 | 19.4k | 0.8 |

## Gates

| Gate | Runs | Failures | Minutes | Longest | Packages run | Packages cached |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| green | 8 | 3 | 0.5 | 0.1 |  |  |
| polish | 5 | 0 | 2.6 | 1.2 |  |  |
| check | 5 | 0 | 7.3 | 1.6 |  |  |
| chain-gate | 3 | 1 | 19.6 | 7.7 | 64 | 10 |
| bench | 1 | 0 | 0.0 | 0.0 |  |  |
| quick | 31 | 9 | 8.0 | 0.9 |  |  |

## Review

| Stage | Raised | Refuted | Fixed | Deferred |
| --- | ---: | ---: | ---: | ---: |
| spec | 2 | 0 | 0 | 2 |
| quality | 27 | 3 | 22 | 2 |

## Disputes

_No test was disputed._

## Failures

| Kind | Where | Gate | Times | Cause | Last cause |
| --- | --- | --- | ---: | --- | --- |
| gate | 03-01 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/budget_guard_test.dart |  |
| gate | 03-02 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/agent_launcher_test.dart |  |
| gate | 03-04 | green | 1 | verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/agents/ladder_test.dart |  |
| gate | review/spec/S1-fix | quick | 2 | tests removed or weakened |  |
| gate | review/spec/S2-fix | quick | 2 | tests removed or weakened |  |
| gate | review/quality/Q2-fix | quick | 2 | tests removed or weakened |  |
| gate | review/quality/Q4-fix | quick | 2 | tests removed or weakened |  |
| gate | review/quality/Q20-fix | quick | 1 | 1 analyzer diagnostic(s) |  |
| gate | review/quality/gate | chain-gate | 1 | failed: format |  |
