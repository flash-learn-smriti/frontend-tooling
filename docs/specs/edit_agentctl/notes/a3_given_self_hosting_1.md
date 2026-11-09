---
tags:
  - spec-note
topic: edit_agentctl
kind: behaviour
id: A3
---
# A3 · Given SELF_HOSTING=1

Given `SELF_HOSTING=1`, when `feature-start` creates requirements.md, then its frontmatter has `self_hosting: true`; without it the key is absent and the flag reads false.
