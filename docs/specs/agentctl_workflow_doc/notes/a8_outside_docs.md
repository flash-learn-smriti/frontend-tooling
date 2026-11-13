---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: behaviour
id: A8
---
# A8 · Stale text outside docs/ is gone

Given step 02-07 committed:
- `.claude/skills/plan-feature/SKILL.md` no longer holds `agents can never write those paths`;
- `tool/agentctl/templates/feature-pr.md` no longer holds `won't start until the previous one is merged`;
- `tool/agentctl/config.yaml` no longer holds `format-2`;
- `tool/agentctl_trusted.sh` no longer holds `lib/src/spec.dart`;
- the `_workResult` comment in `tool/agentctl/lib/src/agents/domain/roles.dart` no longer ends with `` `tool/` ``.

Then `just agentctl-test` passes.

## Decisions

D6.
