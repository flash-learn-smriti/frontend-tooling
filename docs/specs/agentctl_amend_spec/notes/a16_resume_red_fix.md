---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A16
---
# A16 · a resume after the amend commit runs the red-fix first

Given 01-02's last commit is `amend` (the run stopped before its red-fix), when green runs for 01-02, then it calls `redFix` with the ruling text of the step's last `disputes.json` entry before the first climb. With no entry, the ruling text is `The step was amended in <sha8>; correct the tests to it.`, taken from that commit.

## Decisions

D12.
