---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A8
---
# A8 · what tests:, deps:, files: and passes_at_red: may become

Given a step file and an edit of it:
- renaming, adding or dropping a case gets no issue;
- adding, removing, renaming or reordering a test file gets `<path>: amends the test files of tests:`;
- in the disputed step, a new `add:` entry gets no issue and `addedDeps` returns it under its package;
- in the disputed step, a dropped `add:` entry or a changed `remove:` gets `<path>: amends deps: beyond new add: entries`;
- in a later step, any `deps:` change gets no issue;
- a new `files:` entry or `passes_at_red:` case gets no issue, and neither does a reordered list;
- a dropped or replaced `files:` entry gets `<path>: amends files: beyond new entries`, a dropped `passes_at_red:` case `<path>: amends passes_at_red: beyond new entries`;
- a `files:` grown to four entries gets `<path>: files: lists 4 files, at most 3`.

## Decisions

D4, D8.
