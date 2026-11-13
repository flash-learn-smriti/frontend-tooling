---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: term
---
# concept note

A note in `docs/workflow/` that owns one concept family of the agent workflow (D1, D2): the only
place its facts are stated. Every other doc links the note's heading instead.

## Facts

- Frontmatter: `title`, `aliases` (the concept's plain names), `tags: [workflow]`,
  `status: current`, `related` (the hub and the notes it links most) (D9).
- Body: one opening paragraph saying what the concept is and where it sits in the run, then one
  `##` heading per member (a phase, a gate, a role, a mode), then `## In the code` (symbols and
  config keys, no file:line) and `## Why` (W decisions, spec decision notes) (D9).
- Config values are named by key, not value; no counts or durations (D8).
- Where a doc and the code disagree, the note says what the code does (D16).
- **Signature phrase**: one exact string the step's **Do** gives. It is written verbatim in the
  note and found in no other current doc. The step's `verify:` checks both (D17).
- A **restatement** is any sentence elsewhere giving one of the note's facts. The step that
  writes the note replaces it with a link, keeping only what the other doc needs for its own
  job, such as a runbook's "what to do".

## Decisions

D1, D2, D8, D9, D16, D17.
