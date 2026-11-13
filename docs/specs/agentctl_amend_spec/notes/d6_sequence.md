---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D6
---
# D6 · the sequence

The order of [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]]. Edits are written and committed before any agent or gate runs, since an uncommitted `docs/` change halts the next one. A refusal leaves the files as they were. (user: no objection)
