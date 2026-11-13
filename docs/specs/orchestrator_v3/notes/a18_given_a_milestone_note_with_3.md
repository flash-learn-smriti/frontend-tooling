---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A18
---
# A18 · Given a milestone note with 3

Given a milestone note with 3 features, one `issue: 163`, when `publish-milestone` runs, then the milestone is created, 2 issues are created with their briefs as bodies, #163 is reused, all 3 carry the milestone and are on the board, the 2 new ones as Backlog and #163 keeping its status.
