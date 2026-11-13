---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D6
---
# D6 · rule cases renamed

A rule change that makes an existing case false renames it and adds a case for the new rule, in the same `strict` step: `core, legacy folders, top-level src files and lib/agentctl.dart pass (A7)` → `core and lib/agentctl.dart pass (A7)`; `a folder under lib/src that is not core, an area or a legacy folder is reported once (A6)` → `a folder under lib/src that is not core or an area is reported once (A6)`; `lib/agentctl.dart and orchestrator/entry.dart may construct (A8)` → `lib/agentctl.dart may construct (A8)`. `a core file importing any area is reported (A6)` keeps its name and moves its source to `lib/src/core/failure_bridge.dart`. The only renamed cases of the feature. (user)
