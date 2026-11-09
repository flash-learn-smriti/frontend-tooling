---
tags:
  - spec-note
topic: agentctl_finish
kind: rule
---
# copied line

A line of a spec body (`requirements.md` or `plan.md` without frontmatter, or a step body) whose
normalised form equals a normalised prose line of a note of the same spec. Normalising is
`_proseLines` in `tool/agentctl/lib/src/plan/domain/copy_rules.dart`: lines inside fenced code
and headings are skipped; trim, drop a list marker (`-`, `*` or `1.`), collapse whitespace; keep
it only at 40 characters or more and with a letter or digit outside wikilinks.

The migration replaces such a line by the note's link, keeping the line's leading whitespace
and list marker: `linkCopiedLines` in `lib/src/plan/domain/copied_line_links.dart`.

## Decisions

D6.
