---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A5
---
# A5 · Given a deps commit for 01-01

Given a deps commit for 01-01 exists, when the run resumes, then the deps phase is
skipped and the next unit is `01-01/red`.
