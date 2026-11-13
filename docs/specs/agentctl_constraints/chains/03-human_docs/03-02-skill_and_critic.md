---
id: 03-02
title: "The plan-feature skill and the plan-critic know upgrade:"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D18]
read: []
verify:
  - "grep -q 'upgrade:' .claude/skills/plan-feature/SKILL.md"
  - "grep -q 'upgrade:' .claude/agents/plan-critic.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_constraints
commit: "docs: the plan-feature skill and plan-critic know deps: upgrade:"
---
# 03-02 · Skill and critic

Part of [[specs/agentctl_constraints/plan|plan]] · a [[specs/agentctl_constraints/notes/human_chain|human chain]] step · [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]].

## Goal

The planner writes `upgrade:` when a step needs a newer constraint, and the critic checks it.

## Do

- `.claude/skills/plan-feature/SKILL.md`, the `deps:` bullet under Designing a step: a step that needs a raised, lowered or tightened constraint on an existing dependency lists it under `upgrade:`, never as `remove:` + `add:`.
- `.claude/agents/plan-critic.md`, the dependency check: also flag a step needing a newer constraint than its package's pubspec has without an `upgrade:` entry, and an `upgrade:` that another member's pin makes unresolvable when the critic can see it.

## Don't

- Don't restate the grammar: link `planning.md`.
