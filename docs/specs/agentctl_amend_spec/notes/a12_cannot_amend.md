---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A12
---
# A12 · the amender declines or answers badly

Given the plan-amender's structured result, when it is parsed:
- `status: cannot_amend` with summary `needs a Decision` gives `Left('the plan-amender could not amend the step: needs a Decision')`;
- `amended` with no edit gives `Left('the plan-amender returned no edit')`;
- an empty path gives `Left('the plan-amender returned an edit with no path')`;
- the same path twice gives `Left('the plan-amender edited <path> twice')`;
- two good edits give `Right` with both, in order, and the summary.

## Decisions

D3, D10.
