---
tags:
  - spec-note
topic: agentctl_legacy
kind: decision
id: D11
---
# D11 · the placement map

Every legacy file goes where the [[specs/agentctl_legacy/notes/placement_map|placement map]] says; gate implementations are `gates/presentation/*_gate.dart`, renamed where a name is taken (`gate_runner` → `gates.dart`, `paths` → `state_paths.dart`, `status` → `status_file.dart`, `milestones` → `publish_milestone.dart`). (user: no objection)
