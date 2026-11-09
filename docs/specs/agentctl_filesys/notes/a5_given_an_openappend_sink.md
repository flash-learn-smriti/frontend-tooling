---
tags:
  - spec-note
topic: agentctl_filesys
kind: behaviour
id: A5
---
# A5 · Given an openAppend sink

Given an `openAppend` sink, when `writeln` is called per stdout line and once
with `# stderr: …`, then after `close` the file equals today's transcript (append mode:
earlier content kept, parent created).
