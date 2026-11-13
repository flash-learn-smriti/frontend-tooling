---
id: 01-02
title: Parse the old Decisions rows
packages: [tool/agentctl]
tdd: strict
decisions: [D7, D15]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/old_entries.dart
stubs: |
  // old_entries.dart
  List<OldEntry> oldDecisions(String plan) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/old_decisions_test.dart
    cases:
      - "parses each row's id, raw topic cell and decision cell, with its line (A3)"
      - "unescapes an escaped pipe in the decision and keeps unescaped pipes inside wikilinks and backticks (A3)"
      - "splits the topic at the first pipe outside wikilinks and backticks (A3)"
      - "keeps a struck-through row's ~~ in its topic and text (A2)"
      - "skips rows inside fenced code and rows of other tables (A3)"
      - "over 200 seeded random tables finds every generated row once, with its cells (A3)"
exemplar: tool/agentctl/test/plan/domain/changed_lines_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/old_decisions_test.dart"
forbid: ['\bprint\(', '\bdart:io\b']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): parse old Decisions rows"
---
# 01-02 · Old decisions

Part of [[specs/agentctl_finish/plan|plan]] · [[specs/agentctl_finish/notes/old_forms|old forms]] · [[specs/agentctl_finish/notes/old_entry|OldEntry]].

## Goal

`oldDecisions` returns every Decisions row of a `plan.md`, in order, as an `OldEntry` (A2, A3).

## Do

- `oldDecisions(String plan)` beside `oldExamples`: split on `\n`, track fenced code the same way, and take each line `decisionRowPattern` matches; `start` is its index and `end` is `start + 1`.
- Cells: after the id cell, scan for the next `|` that is not preceded by `\` and not inside `[[…]]` or a backtick span; `topic` is the text before it, trimmed. `text` is everything after it up to the line's last `|`, trimmed, with `\|` replaced by `|`.
- Tests: the two rows of A3, a struck row as in A2, a row whose topic holds `` `a|b` ``, a `| B1 | x | y |` row of another table, and a row inside a fence. The property case builds random rows from `Random(13)` (topic words, decision words with wikilinks `[[x|y]]` and `\|`) and checks every row comes back once with its topic and unescaped text.

## Don't

- Don't touch `oldExamples` or `OldEntry`.
- Don't drop the table's header or separator here: 01-05's rewrite does.
