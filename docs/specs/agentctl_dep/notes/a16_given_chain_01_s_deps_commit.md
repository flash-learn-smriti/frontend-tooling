---
tags:
  - spec-note
topic: agentctl_dep
kind: behaviour
id: A16
---
# A16 · Given chain 01's deps commit already

Given chain 01's deps commit already moved `demo` to `0.2.0` on the feature branch,
when `plan-check`, `publish-plan` or preflight runs, then chain 01's `0.1.0 → 0.2.0` is still
accepted, because the baseline is each pubspec at `git merge-base HEAD origin/dev` (HEAD when
there is no `origin/dev`).
