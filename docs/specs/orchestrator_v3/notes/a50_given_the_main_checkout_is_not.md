---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A50
---
# A50 · Given the main checkout is not

Given the main checkout is not on `dev`, or has uncommitted changes other than the milestone note, when `publish-milestone` runs, then it refuses before any commit or GitHub call.
