---
tags:
  - spec-note
topic: orchestrator_v3
kind: rule
---
# Linked notes

Requirement 1: a thing mentioned across a spec's files gets one note, linked, and agents receive it.

- **Where**: `docs/specs/<topic>/notes/<snake_name>.md`, frontmatter `tags: [spec-note]`, `topic`, `kind: entity | component | rule | term`. Body: definition, repository path, facts, the Decisions that govern it.
- **Links**: path-qualified, `[[specs/<topic>/notes/<name>|Label]]`, on the first mention in each file; inside a table escape the pipe `\|`. Never in parsed places (step frontmatter, the `D1` cell, the requirements metadata table and Progress block, the Goals table).
- **Rule** (`identifierIssues`, plan-check): a backticked PascalCase identifier with at least two humps (`` `DeckOptionsModel` ``, `` `GitHub` ``; not `` `Failure` ``, not `` `Foo.bar` ``) that appears in the **bodies** (frontmatter excluded) of ≥ 3 of requirements.md, plan.md and the step files needs `notes/<snake_case>.md` (`DeckOptionsModel` → `deck_options_model`, `GitHub` → `git_hub`) to exist **and** at least one of those files to link it. Notes themselves don't count.
- **Briefs**: `stepContext` appends a `Linked notes` section with the body (frontmatter stripped) of every distinct `[[specs/<topic>/notes/<name>…]]` target in the step file, in first-appearance order, depth 1. Other links are not inlined.
- **Acceptance examples** reach the brief whole: the `- **An** —` line plus its continuation lines, up to the next list item, heading or blank line.
