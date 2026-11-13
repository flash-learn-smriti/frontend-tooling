---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A22
---
# A22 · Given a dependency cycle A→B→A in

Given a dependency cycle A→B→A in the note, when `publish-milestone` runs, then it fails before any GitHub call.
