---
tags:
  - spec-note
topic: agentctl_filesys
kind: decision
id: D23
---
# D23 · Direct-io rule

`directIoIssues(sources)` in `core/layout/direct_io_rules.dart`: after `stripComments`, a line of a non-generated file outside `lib/src/workspace/data/` matching `\b(File|Directory|Link)\(`, `\b(File|Directory)\.`, `\bFileSystemEntity\b`, `\bRandomAccessFile\b`, `\bIOSink\b`, `\bFileMode\b`, `\bFileLock\b` or `\bDateTime\.now\(` is an issue; the rule file itself is exempt. String literals are not stripped (same as the stub scan), so no step leaves these tokens in a string. *(planner)*
