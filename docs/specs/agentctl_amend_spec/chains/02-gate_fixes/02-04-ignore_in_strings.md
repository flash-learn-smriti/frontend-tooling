---
id: 02-04
title: "An ignore inside a string literal is no ignore comment"
packages: [tool/agentctl]
tdd: strict
decisions: [D26]
read: []
files:
  - tool/agentctl/lib/src/dart_source.dart
stubs: |
  // lib/src/dart_source.dart — not a tdd-stub: `isIgnoreComment` keeps its
  // signature.
tests:
  - file: tool/agentctl/test/dart_source_test.dart
    cases:
      - "isIgnoreComment skips an ignore inside a single- or double-quoted string (A25)"
      - "isIgnoreComment skips an ignore inside a raw string (A25)"
      - "isIgnoreComment spots an ignore comment after a string on the same line (A25)"
      - "isIgnoreComment still spots a plain ignore comment and skips other comments (A25)"
passes_at_red:
  - "isIgnoreComment spots an ignore comment after a string on the same line (A25)"
  - "isIgnoreComment still spots a plain ignore comment and skips other comments (A25)"
exemplar: tool/agentctl/test/dart_source_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/dart_source_test.dart test/polish_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "fix(agentctl): an ignore inside a string is no ignore comment"
---
# 02-04 · Ignore in strings

Part of [[specs/agentctl_amend_spec/plan|plan]].

## Goal

A test or a gate that writes `// ignore:` inside a string no longer fails polish as a new ignore
comment, as the stub scan already skips its marker inside strings (A25).

## Do

- `dart_source.dart`, `isIgnoreComment`: a match of `_ignore` counts only when the text before it
  ends in code. That holds when `_codeMask('${line.substring(0, m.start)} ')` is true at its last
  offset. True when any match counts.
- Add a `ponytail:` to its comment: it judges one line, so a line inside a multi-line string has
  no context.
- Tests pass line literals, such as `"final s = '// ignore: x';"`, `'final s = "// ignore: x";'`,
  `"final s = r'// ignore: x';"` and `"f('a'); // ignore: x"`.

## Don't

- Don't change `_codeMask` or `stubCount`.
- Don't make polish read whole files: `addedLines` gives it lines.
