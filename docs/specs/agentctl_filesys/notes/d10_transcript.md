---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D10
---
# D10 · Transcript

`ClaudeCli` writes through `FileStore.openAppend` → [[specs/agentctl_filesys/notes/line_sink|LineSink]] (`writeln`, `close`), same lines and order. *(planner, no objection)*
