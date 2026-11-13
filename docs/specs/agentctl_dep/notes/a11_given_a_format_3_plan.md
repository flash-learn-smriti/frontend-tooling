---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A11
---
# A11 · Given a format-3 plan

Given a format-3 plan, when a step adds a package the baseline already depends on, or
one an earlier step added, or removes one that is no dependency, then `plan-check` rejects it;
removing a package an earlier step added is accepted.
