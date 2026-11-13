---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A4
---
# A4 · red-fix, then green with the amendment

Given a committed amendment of 01-02, when the green phase continues, then `redFix` runs with the [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]] of the step's last `disputes.json` entry, which now holds `amendment: {sha, summary}`. Then the implementer climbs again from the disputed rung, its `Arbiter ruling on your test dispute` section being that text, a blank line and the corrected note. The step finishes green as after a `test_wrong` ruling.

## Decisions

D6, D12.
