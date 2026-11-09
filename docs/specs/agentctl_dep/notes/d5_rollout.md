---
tags:
  - spec-note
topic: agentctl_dep
kind: decision
id: D5
---
# D5 · Rollout

The new rules apply to `format: 3` plans only. Format 2 validates as today (its agents can no longer edit pubspecs, so they bump nothing; the ground rules tell them to skip a **Do** bullet that bumps or edits a pubspec). A format-2 step with `version:` or `deps:` is rejected. *(user; the rejection and the skip: planner)*
