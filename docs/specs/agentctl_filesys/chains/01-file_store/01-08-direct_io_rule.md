---
id: 01-08
title: "Direct-io rule"
packages: [tool/agentctl]
tdd: strict
decisions: [D6, D23]
read: []
files:
  - tool/agentctl/lib/src/core/layout/direct_io_rules.dart
stubs: |
  // tool/agentctl/lib/src/core/layout/direct_io_rules.dart
  /// Package-relative lib/ path → source. `<path>:<line>: direct io (<token>)`.
  List<String> directIoIssues(Map<String, String> sources) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/core/layout/direct_io_rules_test.dart
    cases:
      - "a legacy file calling File( is reported with its line and token (A7)"
      - "Directory.systemTemp, FileSystemEntity, RandomAccessFile, IOSink, FileMode and FileLock are each reported (A7)"
      - "DateTime.now( is reported (A7)"
      - "lib/src/workspace/data/ files, generated files and the rule file itself are exempt (A7)"
      - "a comment is ignored and line numbers stay real after a block comment (A7)"
      - "FileSystemFailure, files.read and a word that merely ends in File are not reported (A7)"
passes_at_red: []
exemplar: tool/agentctl/test/core/layout/construction_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/layout/direct_io_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
commit: "feat(agentctl): direct-io structure rule"
---
# 01-08 · Direct-io rule

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/direct_io_rule|direct-io rule]].

## Goal

A pure check finds a file that touches the filesystem or the wall clock outside the one adapter folder (A7).

## Do

- After `stripComments` (`lib/src/dart_source.dart`) with block-comment newlines kept (copy the three-line `_keepBlockNewlines` of `construction_rules.dart`; only the rule file is in `files:`), test each line against the patterns of the note; report `<path>:<line>: direct io (<matched token>)`.
- Exempt `isGenerated(path)`, paths starting with `lib/src/workspace/data/`, and the rule file itself (`lib/src/core/layout/direct_io_rules.dart` holds the patterns as text and string literals are not stripped); nothing else.
- No I/O in this file.

## Don't

- Don't wire it into `structure_test.dart` (05-11, when the tree is clean).
- Don't strip string literals.
