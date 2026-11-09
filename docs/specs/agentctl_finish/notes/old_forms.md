---
tags:
  - spec-note
topic: agentctl_finish
kind: term
---
# old forms

The two inline shapes a pre-format-4 spec keeps its acceptance examples and decisions in.

- **Acceptance bullet** — in `requirements.md`, outside fenced code, a line matching
  `acceptanceBulletPattern` (`tool/agentctl/lib/src/plan/domain/spec_text.dart`), or the same
  with `~~` before the id (`- ~~**A5** — …~~`). Its text is the rest of the line after the id
  token and an optional `—`, `-` or `:` separator, with a leading `~~` kept; its continuation
  lines are the following lines up to a blank line, a heading or the next list item (`^\s*[-*]\s`),
  each with its leading whitespace removed. A trailing ` ^a<n>` block id is removed.
- **Decision row** — in `plan.md`, outside fenced code, a line matching `decisionRowPattern`.
  Its topic is the cell after the id, up to the next `|` that is not escaped (`\|`) and not
  inside `[[…]]` or backticks; its decision is everything after that pipe up to the line's last
  `|`, trimmed, with `\|` unescaped. Decision cells hold unescaped pipes inside wikilinks
  (`agentctl_filesys`).
- Both forms appear only once per id; no finished spec has duplicate ids.

## Decisions

D7.
