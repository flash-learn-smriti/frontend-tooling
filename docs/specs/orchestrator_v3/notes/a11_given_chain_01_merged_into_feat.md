---
tags:
  - spec-note
topic: orchestrator_v3
kind: behaviour
id: A11
---
# A11 · Given chain 01 merged into feat-t

Given chain 01 merged into `feat-t` with a merge commit, when restack runs, then chain 02's PR base becomes `feat-t`, `origin/feat-t` is merged into `feat-t--02`, and every push is a fast-forward.
