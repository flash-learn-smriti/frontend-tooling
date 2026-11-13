---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: rule
---
# review split

What the quality review does when a batch's reviewer runs out of tokens.

## The rule

- A batch `B<n>` of two or more files launches with `runFixed(overrunOk: true)`; a one-file batch, a spec review and a half launch as before and halt on an overrun.
- On an overrun, `halves` (`tool/agentctl/lib/src/chain/domain/review_batches.dart`) splits the batch's files in order, the first half taking the odd one; `B<n>a` and `B<n>b` are reviewed under `review/quality/B<n>a` and `review/quality/B<n>b`, each with its own phase budget.
- Their findings carry the half as `source`; `ReviewDiffs.unitDiff` gives a half's diff from its id. Each half is marked reviewed when done, `B<n>` after both, and a reviewed half sends a resumed run straight to the other.

## Decisions

D29.
