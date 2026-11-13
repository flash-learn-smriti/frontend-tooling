---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A28
---
# A28 · an overrun review batch is reviewed in halves

Given quality batch B2 of three files, when its reviewer is killed at the run limit, then `review/quality/B2a` reviews the first two files and `review/quality/B2b` the last, each with its half's diff, their findings carry `B2a` and `B2b` as source, `unitDiff` of each gives that half's diff, and B2 is marked reviewed after both. A half that overruns halts as today, as does a one-file batch. A resumed run with `B2a` reviewed launches only `B2b` for batch 2.

## Decisions

D29.
