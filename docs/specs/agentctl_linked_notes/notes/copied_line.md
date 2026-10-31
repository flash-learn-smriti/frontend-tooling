---
tags:
  - spec-note
topic: agentctl_linked_notes
kind: rule
---
# copied line

A note's text belongs in the note. `plan-check` reports a line of a note's prose that a spec
file repeats verbatim instead of linking it.

Where it lives: `copiedLineIssues` in `tool/agentctl/lib/src/plan/domain/copy_rules.dart`.

## Facts

- Issue: `<file>: a line of notes/<name>.md is copied here; link the note instead: "<the first
  60 characters>"`.
- Compared on both sides: prose only. Frontmatter, fenced code blocks, a note's `#` headings and
  lines holding nothing but a wikilink or a list marker are dropped, and a step file is compared
  on its body, never its frontmatter.
- Each remaining line is trimmed and its inner runs of whitespace collapsed to one space before
  it is measured and matched, so a reflowed copy is still a copy.
- Only lines of 40 characters or more after that normalisation are considered; shorter ones are
  free to repeat.
- The files compared are requirements.md, plan.md and every step body of the same spec. Notes
  are not compared with each other.

## Decisions

D11, D15.
