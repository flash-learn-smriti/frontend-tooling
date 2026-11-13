---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: behaviour
id: A20
---
# A20 · the check gate judges the net change

Given a step whose agent commits changed a file, when the check gate reads the step's agent changes, then a file that a later agent or human commit restored, or that an agent added and later deleted, is none of them, and each path's status is its status against the step base. A file only `human` or `deps` commits changed is none either; an uncommitted change and an untracked file under a package are, a sandbox placeholder at the root is not.

## Decisions

D22.
