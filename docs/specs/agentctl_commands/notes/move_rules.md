---
tags:
  - spec-note
topic: agentctl_commands
kind: rule
---
# Move rules

How code leaves an oversized file or the dispatch `switch` in a `tdd: refactor` step.

## Facts

- Cut the listed declarations and paste them into the target file unchanged. Allowed edits in
  a moved body: a private name another file now needs becomes public (drop the underscore,
  nothing else); a parameter whose `const` system-adapter default would import another
  area's `data/` becomes `required` when the step says so; imports.
- Point every importer of a moved symbol at its new file in the same step. Importers outside
  `files:` may only change their `import`/`export` lines
  ([[specs/agentctl_commands/notes/import_only_edits|import-only edits]]).
- A file in an area folder imports another area only through its `domain/`, plus `core/` and
  legacy files (`orchestrator/`, `commands/`, `lib/src/*.dart`); `test/structure_test.dart`
  enforces it.
- Tests stay in their files; only their imports, and the argument a now-required parameter
  needs, change. No case is renamed, merged or split, and none loses an assertion.
- The source file's `lineCapAllowlist` entry (`lib/src/core/layout/line_cap.dart`) is deleted
  in the step where the file first ends at or under 400 lines; that step lists
  `line_cap.dart`. Nothing is ever added to the list.
- A moved file imports what it uses directly (`chain/domain/entities/budgets.dart`, not the
  `config.dart` barrel; `config.dart` itself stays for `agentctl_modules`).
- Never reorder, merge or reword a log line, JSON key, error text or exit code.
- `tool/agentctl/pubspec.yaml`'s version changes only in a chain's first step.

## Decisions

D16, D18, D20, D23
