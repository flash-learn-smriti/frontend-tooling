---
id: 03-02
title: "planning.md describes format 4"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D1, D2, D7, D12, D14, D18]
read: []
verify:
  - "grep -q 'format: 4' docs/guides/planning.md"
  - "grep -q 'kind: behaviour' docs/guides/documentation.md"
  - "! grep -n 'Decisions table' docs/guides/planning.md docs/guides/documentation.md"
  - just docs-check
  - just plan-check TOPIC=agentctl_linked_notes
commit: "docs: planning.md describes format 4"
---
# 03-02 · The planning guide

Part of [[specs/agentctl_linked_notes/plan|plan]] · a
[[specs/agentctl_linked_notes/notes/human_chain|human chain]] step ·
[[specs/agentctl_linked_notes/notes/format_4|format 4]] ·
[[specs/agentctl_linked_notes/notes/copied_line|copied line]] ·
[[specs/agentctl_linked_notes/notes/behaviour_note|behaviour note]] ·
[[specs/agentctl_linked_notes/notes/decision_note|decision note]].

## Goal

The canonical description of the spec format describes format 4, so every agent that reads it is
told where decisions and acceptance examples live (A21).

## Do

- `docs/guides/planning.md`, **The spec folder**: the six note kinds, the `a<n>_`/`d<n>_` file
  names, the `id:` frontmatter, the two lists of links, and the copy rule — in the voice of the
  section, linking the two new templates.
- The same section's **format 3** paragraph gains format 4: it keeps every format-3 rule, adds
  the note rules, and a format-3 plan validates as before.
- **plan.md**: the Decisions bullet becomes the list of links; **Step files**: the `decisions:`
  comment says the ids resolve to the spec's decision notes.
- The `plan-check` sentence of **The spec folder** lists what the note rules reject: a kind
  outside the six, a malformed or duplicated id, an id a step names or cites with no note, a
  dangling note link, an orphan behaviour or decision note, a copied line, and the two old
  inline forms.
- `docs/guides/documentation.md`: the **Spec notes** bullet lists the six kinds and the three
  templates, the **Insert template** bullet names `spec_behaviour` and `spec_decision`, and the
  **Keep parsed places plain** bullet replaces the `plan.md` Decisions row with a note's `id:`
  and a step's `decisions:`.
- Keep every other section of both guides — step size, dependencies and versions, the chain run,
  halts, the vault folders — as it is.

## Don't

- Don't copy a note's prose into either guide: write the rules in the guide's own words, as a
  guide is read by every agent and a note by one step.
- Don't touch `docs/workflow/*`, the lessons files or the package guides.
