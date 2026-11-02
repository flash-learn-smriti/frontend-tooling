---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A27
---
# A27 · a lessons file stays within its cap

Given a lessons file that wrap-up's new entries push past `lessonsFileCap`, when the merge returns lines still over the cap, or no fewer than the document had, then only the newest cap entries are kept. A merged line without a known tag is dropped. A file within the cap is kept unchanged and no merge runs.

## Decisions

D28.
