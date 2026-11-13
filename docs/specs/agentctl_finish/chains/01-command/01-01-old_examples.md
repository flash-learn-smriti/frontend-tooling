---
id: 01-01
title: Parse the old acceptance bullets
packages: [tool/agentctl]
tdd: strict
version: 0.93.0
decisions: [D7, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/old_entry.dart
  - tool/agentctl/lib/src/plan/domain/old_entries.dart
stubs: |
  // entities/old_entry.dart — freezed, exactly as the OldEntry note shows, with its generated part.
  // old_entries.dart
  List<OldEntry> oldExamples(String requirements) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/old_examples_test.dart
    cases:
      - "parses each bullet's id, its text after the dash and its continuation lines, with the line span (A1)"
      - "drops the continuation indent and a trailing block id (A1)"
      - "keeps a struck-through bullet's ~~ markup in its text (A2)"
      - "ends a bullet at a blank line, a heading or the next list item, and skips fenced code (A1)"
      - "ignores bold ids inside prose and a backticked bullet quoted in a sentence (A1)"
      - "over 200 seeded random documents finds every generated bullet once, in order, with its text (A1)"
exemplar: tool/agentctl/test/plan/domain/changed_lines_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/old_examples_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): parse old acceptance bullets"
---
# 01-01 · Old examples

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/old_forms|old forms]] · [[specs/agentctl_finish/notes/old_entry|OldEntry]].

## Goal

`oldExamples` returns every acceptance bullet of a `requirements.md`, in order, as an `OldEntry` (A1, A2).

## Do

- Create the freezed `OldEntry` exactly as its note shows, in `lib/src/plan/domain/entities/old_entry.dart`.
- `oldExamples(String requirements)`: split on `\n`, track fenced code (a trimmed line starting with three backticks toggles it), and take a bullet where `acceptanceBulletPattern` from `spec_text.dart` matches, or the same with `~~` before the id. `topic` is null.
- The text: the line after its id token and the optional `—`, `-` or `:` separator, re-prefixed with `~~` when the bullet had it; then each continuation line trimmed of its leading whitespace, joined by `\n`; finally a trailing ` ^a<n>` removed. `end` is the index after the last continuation line.
- Tests: a requirements fixture with a two-line bullet ending `^a1`, a one-line bullet, a struck pair as in A2, a bullet inside a fence, a `## ` heading right after a bullet, and a prose line quoting a bullet in backticks that must not match. The property case builds random documents of bullets (ids `A1…An`, 0–2 continuation lines), prose lines from `Random(11)`, each bullet and prose line separated by a blank line or a heading (a prose line straight after a bullet would be its continuation), and compares ids, texts and spans.

## Don't

- Don't parse decision rows here: that is 01-02.
- Don't strip markdown or derive titles: [[specs/agentctl_finish/notes/migrated_note|MigratedNote]] (01-03) does that.
