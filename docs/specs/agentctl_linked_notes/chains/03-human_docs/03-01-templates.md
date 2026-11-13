---
id: 03-01
title: "The behaviour and decision templates"
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.83.1
decisions: [D3, D5, D7, D16]
read: []
verify:
  - "grep -q 'kind: behaviour' docs/_templates/spec_behaviour.md"
  - "grep -q 'id: A1' docs/_templates/spec_behaviour.md"
  - "grep -q 'kind: decision' docs/_templates/spec_decision.md"
  - "grep -q 'id: D1' docs/_templates/spec_decision.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_linked_notes
commit: "docs: templates for a behaviour and a decision note"
---
# 03-01 · Templates

Part of [[specs/agentctl_linked_notes/plan|plan]] · a
[[specs/agentctl_linked_notes/notes/human_chain|human chain]] step ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]].

## Goal

A planner writing a format-4 spec has a template per new kind, and the requirements template
asks for links instead of bullets (A20).

## Do

- `docs/_templates/spec_behaviour.md`: frontmatter `tags: [spec-note]` (block list, as
  `spec_note.md` writes it), `topic: {{topic}}`, `kind: behaviour`, `id: A1`; H1
  `# A1 · {{title}}`; a comment giving the file name `a<n>_<slug>.md`, the Given/When/Then
  shape and that `requirements.md` links it; then the example text and a `## Decisions` line.
- `docs/_templates/spec_decision.md`: the same with `kind: decision`, `id: D1`, H1
  `# D1 · {{title}}`, the file name `d<n>_<slug>.md`, and a comment that the body ends with
  `(user)`, `(user: no objection)` or `*(planner)*` and that `plan.md` links it.
- `docs/_templates/spec_note.md`: extend the `kind` comment to the six kinds, point at the two
  new templates for behaviour and decision notes, and make its `## Decisions` line say the
  decision notes that govern it rather than the rows of plan.md.
- `docs/_templates/spec_requirements.md`: the `## Acceptance examples` comment and placeholder
  become a list of one link per example
  (`- [[specs/{{topic}}/notes/a1_<slug>|A1 — <title>]]`), and the `## Decisions` line points at
  plan.md's list of links.
- `docs/bases/notes.base`: add `id` to `properties` and to the table's `order`, after `kind`.

## Don't

- Don't migrate a spec: no file under `docs/specs/` changes in this chain.
- Don't rename or retire `docs/_templates/spec_note.md`; the four older kinds keep using it.
