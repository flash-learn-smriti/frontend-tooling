---
id: 01-05
title: "A note's prose copied into a spec file"
packages: [tool/agentctl]
tdd: strict
decisions: [D11, D14]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/copy_rules.dart
stubs: |
  // lib/src/plan/domain/copy_rules.dart
  /// Lines of a note's prose repeated verbatim in the spec's other files.
  List<String> copiedLineIssues(
    Plan plan,
    List<LinkedNote> notes,
    Map<String, String> bodies,
  ) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/copy_rules_test.dart
    cases:
      - "reports a line of a note's prose found in requirements.md, plan.md and a step body (A11)"
      - "ignores a line shorter than 40 characters (A11)"
      - "ignores a line inside a fenced block, in the note or in the file (A11)"
      - "ignores the note's headings and a line holding only a wikilink or a list marker (A11)"
      - "reports a copy that differs only in leading, trailing or repeated inner whitespace (A11)"
      - "names the file, the note and the line's first 60 characters (A11)"
exemplar: tool/agentctl/test/plan/domain/versions_table_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/copy_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): plan-check reports a note's text copied into a spec file"
---
# 01-05 · Copied lines

Part of [[specs/agentctl_linked_notes/plan|plan]] ·
[[specs/agentctl_linked_notes/notes/copied_line|copied line]].

## Goal

A note's prose line that a spec file repeats instead of linking the note is reported (A11).

## Do

- `lib/src/plan/domain/copy_rules.dart`: `copiedLineIssues` of the stubs with the message of the
  copied line note, comparing exactly the surface that note describes.
- Normalise a line by trimming it, dropping a leading list marker (`-`, `*`, or a digit and
  `.`) and collapsing every run of whitespace to one space, so a note's bullet and the same
  sentence as plain prose are the same line; keep it only when what is left is 40 characters or
  more and holds something besides a wikilink and punctuation.
- Drop fenced blocks (` ``` ` to the closing fence) and `#` heading lines from both the note
  bodies and the files before comparing.
- Report one issue per note line found, per file, in `bodies` order and then note order; the
  quoted text is the normalised line's first 60 characters, with no ellipsis added.
- Tests build notes with `noteOf` and the bodies as a literal map; the shared line is
  `'A note of a spec holds the text, and nothing else repeats it.'` (61 characters), its
  39-character sibling `'A note of a spec holds its own line 39.'`, and a copy reflowed as
  `'  A note of a spec holds the text,   and nothing else repeats it. '`.

## Don't

- Don't compare a note with another note, and don't compare a step's frontmatter: `bodies` holds
  step bodies only.
- Don't report the same line of the same note twice for one file, however often it appears
  there.
