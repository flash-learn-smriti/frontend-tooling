---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D27
---
# D27 · Line cap

A step that may shrink an allowlisted file lists `core/layout/line_cap.dart` and drops the entry when the file ends at ≤ 400 lines: `repo.dart` (02-06), `github.dart` (05-02 or 05-03), `claude.dart` (06-02). 07-11 pins all three off. *(planner)*
