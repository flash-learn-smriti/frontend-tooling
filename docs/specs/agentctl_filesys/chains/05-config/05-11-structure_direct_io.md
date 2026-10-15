---
id: 05-11
title: "Structure test applies the direct-io rule"
packages: [tool/agentctl]
tdd: characterize
decisions: [D6, D23, D17]
read: []
files: []
tests:
  - file: tool/agentctl/test/structure_test.dart
    cases:
      - "no lib file outside workspace/data touches dart:io files or DateTime.now (A7)"
      - "config.dart is off the line-cap allowlist (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): structure test applies the direct-io rule"
---
# 05-11 · Structure test applies the direct-io rule

Part of [[specs/agentctl_filesys/plan|plan]] · [[specs/agentctl_filesys/notes/direct_io_rule|direct-io rule]] · [[specs/agentctl_filesys/notes/refactor_verify|refactor verify]].

## Goal

The real tree is held to the direct-io rule and the shrunk allowlist (A7, A12).

## Do

- Add the two cases to `test/structure_test.dart`, reading the real `lib/` tree as its other cases do: `directIoIssues(_sources)` is empty, and `lineCapAllowlist` does not contain `lib/src/config.dart`.
- A failing case is a found defect (a site a migration step missed): it halts for a human, never a test to loosen or an exemption to add.

## Don't

- Don't add an exemption to `directIoIssues` or an allowlist entry to make a case pass.
