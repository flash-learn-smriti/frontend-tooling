---
tags:
  - spec-note
topic: agentctl_filesys
kind: rule
---
# Direct-io rule

A pure structure rule: no hand-written lib file outside `lib/src/workspace/data/` touches the
filesystem or the wall clock directly.

Where it lives: `tool/agentctl/lib/src/core/layout/direct_io_rules.dart`,
`List<String> directIoIssues(Map<String, String> sources)`; applied by
`test/structure_test.dart` (05-11).

## Facts

- After `stripComments` (`lib/src/dart_source.dart`), a line matching any of
  `\b(File|Directory|Link)\(`, `\b(File|Directory)\.`, `\bFileSystemEntity\b`,
  `\bRandomAccessFile\b`, `\bIOSink\b`, `\bFileMode\b`, `\bFileLock\b`, `\bDateTime\.now\(`
  is `<path>:<line>: direct io (<token>)`.
- Exempt: `isGenerated` paths, `lib/src/workspace/data/**` and the rule file itself (it holds
  the patterns as text). Nothing else — not the entry points, not the rest of `core/`.
- String literals are not stripped (as in the stub-marker scan), so a prompt or message must
  not contain these tokens; `Platform`, `Process`, `pid`, `exit`, `stdout` are untouched.
- Line numbers stay real after a block comment (same `_keepBlockNewlines` trick as
  `construction_rules.dart`).

## Decisions

D6, D23.
