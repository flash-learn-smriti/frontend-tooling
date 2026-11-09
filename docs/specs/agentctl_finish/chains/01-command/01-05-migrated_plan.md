---
id: 01-05
title: Rewrite plan.md with links and format 4
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/migrated_docs.dart
stubs: |
  // migrated_docs.dart
  String migratedPlan(String text, String topic, List<MigratedNote> notes) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/migrated_plan_test.dart
    cases:
      - "replaces the rows with link lines and drops the table's header and separator (A3)"
      - "sets format: 4 over an older format (A3)"
      - "adds format: 4 to frontmatter without one, and frontmatter to a plan without any (A3)"
      - "keeps the prose under ## Decisions and other tables byte for byte (A3)"
      - "returns a format-4 plan without rows unchanged (A6)"
exemplar: tool/agentctl/test/plan/domain/spec_docs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/migrated_plan_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): rewrite plan.md with note links"
---
# 01-05 · Migrated plan

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/migrated_note|MigratedNote]] · [[specs/agentctl_finish/notes/old_entry|OldEntry]].

## Goal

`migratedPlan` puts each migrated decision's link where its row stood, drops the emptied table's header, and declares `format: 4` (A3).

## Do

- `migratedPlan(text, topic, notes)`: `notes` are the rows' notes in file order; replace each row's line by `- ` plus `noteLink(topic, note)`, from the last backwards.
- Above the first row, remove the separator line (`^\|[\s|:-]+\|$`) directly above it and the header line above that, only when both are there.
- Only after the row and header edits (adding a frontmatter line shifts every `entry.start`), set `format` to `4` with `setFrontmatterValue` from `spec_docs.dart`; prepend `---\nformat: 4\n---\n` to a document without leading frontmatter.
- Tests: the A3 table under `## Decisions` with an intro sentence above it, a `| Package | From | To | Step |` table below it, frontmatter with `format: 2`, frontmatter with no `format:`, and a plan with no frontmatter.

## Don't

- Don't change `migratedRequirements`.
- Don't rely on `setFrontmatterValue` for a document without frontmatter: it returns it unchanged.
