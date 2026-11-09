---
tags:
  - spec-note
topic: orchestrator_v3
kind: decision
id: D4
---
# D4 · Repeated-identifier rule

plan-check error: a backticked PascalCase identifier (≥ 2 humps, exact backtick content) in the bodies of ≥ 3 of requirements.md, plan.md and step files needs `notes/<snake_case>.md` and ≥ 1 link to it from those files. Frontmatter and notes don't count; a spec without a `notes/` folder is exempt, so `improve_identification` stays valid (A1–A3). *(planner: the ≥ 2-humps filter and snake mapping)*
