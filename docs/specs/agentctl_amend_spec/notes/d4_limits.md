---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D4
---
# D4 · what an edit may touch

The rules of [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]]: the disputed step or a later step of its chain; in the frontmatter only `tests:` cases, `deps:`, and new `files:` and `passes_at_red:` entries; the outline (text above `## Goal`, the `##` headings) unchanged. `files:` stays within the step-size cap of three, checked by the rules themselves, since plan-check no longer sizes a step that has run (D17). `requirements.md`, notes, `plan.md`, earlier steps and other chains are refused by the path rule. This reverses the first plan's ban on `files:`: a `files:` list missing a file the **Do** list forces to change was the most frequent halt of October, about 15, while the arbiter ruled `spec_wrong` twice in 66 rulings. (user, 2026-11-01)
