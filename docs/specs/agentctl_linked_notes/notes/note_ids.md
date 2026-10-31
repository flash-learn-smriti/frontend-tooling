---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: rule
---
# note ids

What `plan-check` demands of a spec's notes: valid frontmatter, ids that resolve, links that
resolve, and no note nothing links.

Where it lives: `noteIssues`, `noteIdIssues` and `noteLinkIssues` in
`tool/agentctl/lib/src/plan/domain/note_rules.dart`, `note_id_rules.dart` and
`note_link_rules.dart`.

## Facts

- Frontmatter, every note of the spec, one issue each (`noteIssues`):
  - `<path>: kind must be one of behaviour, component, decision, entity, rule, term`
  - `<path>: tags: must hold spec-note`
  - `<path>: topic: must be <topic>`
  - `<path>: kind: behaviour needs id: A<n>` / `<path>: kind: decision needs id: D<n>`
  - `<path>: id: is only for a behaviour or a decision note`
  - `<dir>: id A1 is declared by notes/a1_x.md and notes/a1_y.md`
- Ids a step names or cites (`noteIdIssues`):
  - `<step path>: decision D22 has no note under specs/<topic>/notes/`
  - `<step path>: cites A31, which no behaviour note of this spec declares`
  Cited ids come from the whole step file, the surface the brief inlines from, so an id that
  cannot resolve can never silently inline nothing.
- Links and orphans (`noteLinkIssues`), over the bodies of requirements.md, plan.md and the
  steps:
  - `<file>: [[specs/<topic>/notes/<name>]] resolves to no note`
  - `<dir>: notes/a9_x.md (A9) is linked from nowhere in requirements.md`
  - `<dir>: notes/d9_x.md (D9) is linked from nowhere in plan.md`
- The id of a behaviour note is `A` and digits, of a decision note `D` and digits; the existing
  regexes for a cited example and a Decisions row accept exactly that shape.
- `stepIssues` stops reporting `decision <id> is not in plan.md` once the plan is format 4; the
  id rules replace it.

## Decisions

D10, D11, D13.
