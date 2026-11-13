---
tags:
  - spec-note
topic: agentctl_workflow_doc
kind: decision
id: D6
---
# D6 · Stale text outside docs/ is fixed too

These are fixed in this feature as well:
- the plan-feature skill's "agents can never write those paths" line, and its `planning.md` links;
- `tool/agentctl/templates/feature-pr.md`'s "the next chain won't start until the previous one is merged";
- the `brief_tokens` comment in `tool/agentctl/config.yaml`;
- the `spec.dart` path in the `tool/agentctl_trusted.sh` comment;
- the `tool/` wording of the `_workResult` doc comment in `roles.dart`.

The same "frozen test or `tool/`" wording in `prompts/fixer.md` and the brief strings in `brief_fragments.dart` is agent-facing behaviour, not a comment, so it is left for a follow-up. (user; the prompt and brief strings *(planner)*)
