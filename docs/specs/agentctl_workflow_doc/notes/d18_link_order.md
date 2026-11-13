---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D18
---
# D18 · Links only to notes that exist

A step links only notes that exist by then: its own, or one from an earlier step. Where an earlier note mentions a later concept, it uses plain text, and the later step turns that text into a link (its **Do** names where). Each concept step also adds its row to `agentic_workflow`'s *Where to read next*, so `just docs-check` is clean after every commit. *(planner)*
