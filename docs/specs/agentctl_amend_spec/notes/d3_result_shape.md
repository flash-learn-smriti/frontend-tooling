---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D3
---
# D3 · the result shape

The role returns `{status: amended | cannot_amend, summary, edits: [{path, content}]}`, each edit being the whole new file. The orchestrator compares the parsed old and new files rather than splicing a patch, since no frontmatter writer exists for lists and maps ([[specs/agentctl_amend_spec/notes/amendment|Amendment]]). (user)
