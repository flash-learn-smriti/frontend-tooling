---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D28
---
# D28 · the lessons cap is hard

`capLessons` drops merged lines without a known tag and, when the merge still leaves more than the cap or fails, keeps the newest entries up to the cap. The wrap-up's lessons commit lands after the chain gate, so the next chain's gate was the one that failed on the tested cap (twice, the second on Oct 30). (user)
