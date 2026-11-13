---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D29
---
# D29 · an overrun review batch is reviewed in halves

A quality batch of two or more files launches with `runFixed(overrunOk: true)`. On an overrun its halves, the first taking the odd file, are reviewed as `B<n>a` and `B<n>b` under their own keys (each its own phase budget), once: a half that overruns halts as today, and so do a one-file batch and a spec review. `unitDiff` reads a half's id, so the skeptic gets its diff, and a resumed run with a reviewed half goes straight to the other. The diagnostician and the skeptic keep today's halt. (user: the reviewer; planner: halves, ids and what stays out)
