---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D9
---
# D9 · Merge commits

Chain PRs merge with a merge commit, bottom-up. Restack merges and fast-forward pushes only; the preflight rebase and its force push are removed. Squash, closed-unmerged and out-of-order merges halt (A11–A13, A17). The feature PR into `dev` may still squash.
