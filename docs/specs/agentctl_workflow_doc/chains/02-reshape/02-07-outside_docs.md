---
id: 02-07
title: Stale text outside docs/
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D6]
read: []
verify:
  - '! grep -F "agents can never write those paths" .claude/skills/plan-feature/SKILL.md'
  - '! grep -F "won''t start until the previous one is merged" tool/agentctl/templates/feature-pr.md'
  - '! grep -F "format-2" tool/agentctl/config.yaml'
  - '! grep -F "lib/src/spec.dart" tool/agentctl_trusted.sh'
  - '! grep -E "tool/. \(a wrong test" tool/agentctl/lib/src/agents/domain/roles.dart'
  - 'cd tool/agentctl && dart analyze'
  - just agentctl-test
  - just docs-check
  - just plan-check TOPIC=agentctl_workflow_doc
commit: "chore(agentctl): correct the stale workflow text outside docs"
---
# 02-07 · Outside docs

Part of [[specs/agentctl_workflow_doc/plan|plan]] · a [[specs/agentctl_workflow_doc/notes/human_chain|human chain]] step.

## Goal

The text agents and PR readers see outside `docs/` agrees with the concept notes.

## Do

- `.claude/skills/plan-feature/SKILL.md`, *Human steps*: "agents can never write those paths"
  becomes "agents never write those paths, except `tool/agentctl` under self hosting (see
  **Self hosting** above)". Check that its `[[planning#…]]` links name headings that still
  exist.
- `tool/agentctl/templates/feature-pr.md`: say that each chain stacks on the previous chain's
  ready PR, in place of "won't start until the previous one is merged".
- `tool/agentctl/config.yaml`: the `brief_tokens` comment reads "plan-check: the largest
  implementer or test-writer brief of a step". `tool/agentctl_trusted.sh`: the comment names
  `tool/agentctl/lib/src/plan/domain/spec.dart`.
- `tool/agentctl/lib/src/agents/domain/roles.dart`, the `_workResult` doc comment: "a frozen
  test or a protected path (a wrong test, or a gate misreading correct code)".

## Don't

- Don't change `prompts/fixer.md` or the brief strings in `brief_fragments.dart`: they are
  agent behaviour, listed under the plan's **Follow-ups** (D6).
- Don't touch any Dart line but that comment.
