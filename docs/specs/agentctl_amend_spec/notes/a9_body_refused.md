---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A9
---
# A9 · a changed outline is refused

Given a step file and an edit of it:
- changing text inside `## Goal`, `## Do` or `## Don't` gets no issue;
- changing the H1 or the `Part of` line above `## Goal` gets `<path>: amends the text above ## Goal`;
- adding, removing, renaming or reordering a `## ` heading gets `<path>: amends the ## headings`.

## Decisions

D4.
