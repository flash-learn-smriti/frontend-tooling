---
tags:
  - spec-note
topic: agentctl_amend_spec
kind: decision
id: D2
---
# D2 · the role

`plan-amender` is a fixed role in `roles.dart`: Opus, medium effort (the requirement), read-only, `maxTurns` 40, lessons `planner`, launched by `runFixed` under key `<id>/<phase>/amend`, the phase being the one whose dispute was ruled. It is not configurable in `config.yaml`, like every fixed role. Only a `spec_wrong` ruling launches it. (user: model and effort; user: no objection to the rest)
