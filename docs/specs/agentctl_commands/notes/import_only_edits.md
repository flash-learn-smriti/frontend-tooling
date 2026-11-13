---
tags:
  - spec-note
topic: agentctl_commands
kind: rule
---
# Import-only edits

The prerequisite of this feature, done on `dev` (`chore-import_only_edits`): repointing
imports does not count against a `tdd: refactor` step's `files:`. Not a step of this plan.

Where it lives: `check` and its `_importsOnly` in
`tool/agentctl/lib/src/commands/orchestrator_gates.dart` (02-05 moves both into
`check_gate.dart`); `withoutDirectives` in `tool/agentctl/lib/src/dart_source.dart`.

## Facts

- Without it every hand-written `tool/agentctl` file a step changes must be in `files:` (at
  most three). Splitting `briefs.dart` alone repoints 19 importers.
- In a `tdd: refactor` step a changed `.dart` file outside `files:` is not reported when it is
  modified (not added or deleted) and its source at the step's base and now are equal after
  `withoutDirectives`: every `import`/`export` directive removed (from the keyword and its URI
  to the `;`, `show`/`hide` continuation lines included) and every blank line dropped (a first
  relative import adds a blank line between directive groups).
- Any other edit to such a file, a comment included, is still reported. Other `tdd` modes
  report import-only edits as before.
- Pinned by the `an edit outside files: that only changes imports` group of
  `tool/agentctl/test/check_gate_test.dart` and the `withoutDirectives` case of
  `dart_source_test.dart`.

## Decisions

D3
