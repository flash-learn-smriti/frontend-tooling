---
id: 01-04
title: Rewrite requirements.md with links
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/migrated_docs.dart
stubs: |
  // migrated_docs.dart
  String migratedRequirements(String text, String topic, List<MigratedNote> notes) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/migrated_requirements_test.dart
    cases:
      - "replaces each bullet and its continuation lines with its link line, in place (A1)"
      - "keeps the bullet's leading indent before the link (A1)"
      - "keeps every other line byte for byte (A1)"
      - "names the list of links in the Decisions sentence under ## Decisions only (A5)"
      - "returns a document without bullets unchanged (A6)"
exemplar: tool/agentctl/test/plan/domain/spec_docs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/migrated_requirements_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): rewrite requirements.md with note links"
---
# 01-04 · Migrated requirements

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/migrated_note|MigratedNote]] · [[specs/agentctl_finish/notes/old_entry|OldEntry]].

## Goal

`migratedRequirements` puts each migrated example's link where its bullet stood and fixes the Decisions sentence (A1, A5).

## Do

- `migratedRequirements(text, topic, notes)`: `notes` are the bullets' notes in file order; replace lines `entry.start` until `entry.end` of each by one line: the first replaced line's leading whitespace, `- `, then `noteLink(topic, note)`. Replace from the last entry backwards so earlier spans stay valid.
- Whether or not `notes` is empty (a spec may have rows but no bullets), within the `## Decisions` section only (up to the next `## ` heading), replace `**Decisions** table in` with `**Decisions** list of links in`.
- Tests: build notes with `oldExamples` and `migratedNote` from a fixture holding frontmatter, a Progress block, two bullets (one with a continuation line), an indented bullet, prose between them and a `## Decisions` section; a second fixture also puts the sentence outside `## Decisions`, where it must stay. The unchanged-document fixture holds neither bullets nor the `table in` sentence.

## Don't

- Don't touch the frontmatter or the Progress block.
- Don't rewrite `plan.md` here: that is 01-05.
