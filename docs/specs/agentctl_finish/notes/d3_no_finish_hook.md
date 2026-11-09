---
tags:
  - spec-note
topic: agentctl_finish
kind: decision
id: D3
---
# D3 · No feature-finish hook

`feature-finish` does not run the migration. Every old-format spec is already merged (`custom_themes` with PR #253 on 2026-10-10), every spec in flight is format 4, and `/plan-feature` writes only format 4, so the hook would have no caller; chain 02 migrates `custom_themes` with the rest. (user)
