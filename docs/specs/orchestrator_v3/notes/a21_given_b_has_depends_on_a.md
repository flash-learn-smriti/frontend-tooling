---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A21
---
# A21 · Given B has depends_on: A

Given B has `depends_on: [A]`, when `publish-milestone` runs, then B's issue is blocked by A's.
