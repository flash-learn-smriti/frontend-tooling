---
id: 03-01
title: "Spec text helpers"
packages: [tool/agentctl]
tdd: refactor
decisions: [D3, D10, D16, D20, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/spec_text.dart
  - tool/agentctl/lib/src/orchestrator/briefs.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/orchestrator_units_test.dart test/plan_format2_test.dart test/guide_docs_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): spec text helpers into plan/domain"
---
# 03-01 · Spec text helpers

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]] · [[specs/agentctl_commands/notes/import_only_edits|import-only edits]].

## Goal

The pure markdown and spec-extraction helpers live in `plan/domain/spec_text.dart`, and `briefs.dart` is under the cap and off the allowlist (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.68.0` → `0.69.0` (this chain's only bump).
- `lib/src/plan/domain/spec_text.dart`: `decisionRows`, `citedExamples`, `linkedNotes`, `acceptanceLines`, `sections`, `fenced`, `markdownSection`, bodies unchanged, importing no `data/` or `presentation/` file. `_frontmatter` stays in `briefs.dart` (`linkedNotesSection` and `readEntry` use it).
- `lib/src/orchestrator/briefs.dart`: delete them, import `spec_text.dart`; it ends at about 340 lines.
- `lib/src/core/layout/line_cap.dart`: delete the `'lib/src/orchestrator/briefs.dart'` entry.
- Repoint every importer that uses a moved name, adding the `spec_text.dart` import beside `briefs.dart` where it still needs both (import-only edits): the 16 files under `lib/src/chain/presentation/` that import `briefs.dart`, `lib/src/orchestrator/feature.dart` (`citedExamples`, `acceptanceLines`), `lib/src/commands/plan_check.dart` (`markdownSection`), `lib/src/commands/probe_context.dart` (`sections`), and the tests (`orchestrator_units_test.dart`, `plan_format2_test.dart`, `guide_docs_test.dart`).

## Don't

- Don't edit any importer beyond its `import`/`export` lines; this step relies on the import-only rule (D3).
- Don't move `groundRules`, `stepContext` or the lessons here.
