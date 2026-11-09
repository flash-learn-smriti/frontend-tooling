---
tags:
  - spec-note
topic: edit_agentctl
kind: decision
id: D2
---
# D2 · Flag

`self_hosting: true` in the committed requirements.md frontmatter; absent or `false` is off. `just feature-start TOPIC= ISSUE= SELF_HOSTING=1` (`feature-start --self-hosting`) writes it; the template gets no key (A3).
