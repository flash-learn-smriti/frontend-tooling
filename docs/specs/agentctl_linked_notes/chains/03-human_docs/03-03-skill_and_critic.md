---
id: 03-03
title: "The planner and the critic write format 4"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D5, D7, D10, D12, D16]
read: []
verify:
  - "grep -q 'format: 4' .claude/skills/plan-feature/SKILL.md"
  - "! grep -n 'Decisions table' .claude/skills/plan-feature/SKILL.md .claude/agents/plan-critic.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_linked_notes
commit: "docs: plan-feature and plan-critic write format 4"
---
# 03-03 · Skill and critic

Part of [[specs/agentctl_linked_notes/plan|plan]] · a
[[specs/agentctl_linked_notes/notes/human_chain|human chain]] step ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]] ·
[[specs/agentctl_linked_notes/notes/copied_line|copied line]].

## Goal

The next feature planned writes its decisions and acceptance examples as notes, and the critic
audits them there (A21).

## Do

- `.claude/skills/plan-feature/SKILL.md`, Phase 1: the confirmed acceptance examples are written
  as behaviour notes, one file each, and `requirements.md` lists the links.
- Its Phase 3: `plan.md` is `format: 4` and its **Decisions** section is a list of links to
  decision notes, one per answer, `*(planner)*` kept in the note's body; the **Notes** paragraph
  gains the two new kinds, their file names, their `id:` and the copy rule.
- Its Phase 4 and **Finish**: the planner shows the decisions from the notes, and the hand-off
  commands are unchanged.
- `.claude/agents/plan-critic.md`: its Coverage check reads the behaviour notes, its Conflicts
  check the decision notes, and its Links check gains a missing or duplicated `id:`, an orphan
  behaviour or decision note and a copied line.
- Leave the step format, the sizing rules and the `tdd` modes in both files as they are.

## Don't

- Don't tell the planner to migrate an existing spec, and don't change the `/plan-feature`
  phases themselves.
- Don't restate a note's text in either file: both are read by the planner, not by a step.
