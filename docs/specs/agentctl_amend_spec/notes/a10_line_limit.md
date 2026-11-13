---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A10
---
# A10 · 40 changed lines pass, 41 halt

Given edits whose `changedLines` sum to 40 across two step files, when they are checked, then there is no size issue. With a sum of 41: `the amendment changes 41 lines, more than 40`.

`changedLines` examples:
- identical texts give 0;
- one line replaced gives 2;
- three lines appended give 3;
- a 5-line text against an empty one gives 5;
- two lines swapped gives 2.

## Decisions

D5.
