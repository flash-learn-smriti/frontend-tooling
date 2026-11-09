---
id: 01-06
title: Link the lines copied from a note
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/copy_rules.dart
  - tool/agentctl/lib/src/plan/domain/copied_line_links.dart
stubs: |
  // copy_rules.dart — not a tdd-stub: _proseLines keeps its behaviour and calls this public normaliser.
  String? proseLine(String raw);
  // copied_line_links.dart
  String linkCopiedLines(String body, String topic, List<LinkedNote> notes) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/copied_line_links_test.dart
    cases:
      - "replaces a copied list line with the note's link, keeping its indent and marker (A4)"
      - "labels an id note by its heading with an em dash, another by its heading, one without a heading by its name (A4)"
      - "matches a copy that differs only in spacing and list marker (A4)"
      - "leaves fenced code, headings and lines under 40 characters untouched (A4)"
      - "returns a body without copies unchanged (A6)"
      - "over 200 seeded random bodies copiedLineIssues of the result finds no copy (A4)"
exemplar: tool/agentctl/test/plan/domain/copy_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/copied_line_links_test.dart test/plan/domain/copy_rules_test.dart test/plan/domain/format4_rules_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): link lines copied from a note"
---
# 01-06 · Copied line links

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/copied_line|copied line]].

## Goal

`linkCopiedLines` replaces every line of a body that repeats a note's prose line by that note's link (A4).

## Do

- `copy_rules.dart`: extract the per-line part of `_proseLines` into public `String? proseLine(String raw)` — the normalised line, or null for a heading, a line too short, or one without a letter or digit outside wikilinks; `_proseLines` keeps its fence tracking and calls it, so `copiedLineIssues` is unchanged.
- `linkCopiedLines`: per note, the set of `proseLine` values of its body's lines outside fences; walk the body's lines tracking fences, and replace a line whose `proseLine` is in a note's set by its leading whitespace, its list marker (`-`, `*` or a number and a dot, as `_marker` matches, then one space) when it had one, and `[[specs/<topic>/notes/<name>|<label>]]`. The first matching note in list order wins.
- Label: the note body's first line starting `# `, without the `# `, with ` · ` replaced by ` — `; else the note's name.
- Tests: notes from `noteOf` in `test/support/plan_builders.dart`; the property case builds bodies from `Random(19)` mixing copies of a note's lines (re-spaced, with and without markers) and other lines, and expects `copiedLineIssues(planOf([]), notes, {'x.md': result})` to be empty.

## Don't

- Don't change `copiedLineIssues`' messages or `_minLength`: `test/plan/domain/copy_rules_test.dart` must still pass at the chain gate.
- Don't touch step frontmatter: the caller passes bodies only.
