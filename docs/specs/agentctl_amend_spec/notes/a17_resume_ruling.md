---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A17
---
# A17 · a resumed green keeps the ruling

Given 01-02's last `disputes.json` entry and no `amend` commit as its last commit, when green starts for 01-02, then the first climb's `Arbiter ruling on your test dispute` section is the entry's [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]]:
- followed by a blank line and the corrected note when the verdict is `test_wrong`, or `spec_wrong` with an `amendment`;
- as it is for `implementer_wrong` and for a refused `spec_wrong`;
- empty when the step has no entry.

`rulingText` gives exactly today's text for an entry without `amendment`.

## Decisions

D12.
