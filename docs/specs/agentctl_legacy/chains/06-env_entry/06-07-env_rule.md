---
id: 06-07
title: "Platform.environment is direct I/O"
packages: [tool/agentctl]
tdd: strict
decisions: [D9]
read: []
files:
  - tool/agentctl/lib/src/core/layout/direct_io_rules.dart
stubs: |
  // lib/src/core/layout/direct_io_rules.dart — not a tdd-stub: directIoIssues keeps its signature.
tests:
  - file: tool/agentctl/test/core/layout/direct_io_rules_test.dart
    cases:
      - "Platform.environment is reported as direct io (A5)"
      - "Platform.environment in a workspace/data file or a comment is not reported (A5)"
passes_at_red:
  - "Platform.environment in a workspace/data file or a comment is not reported (A5)"
exemplar: tool/agentctl/test/core/layout/direct_io_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/core/layout/direct_io_rules_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an environment read is direct I/O"
---
# 06-07 · Platform.environment is direct I/O

Part of [[specs/agentctl_legacy/plan|plan]] · [[specs/agentctl_legacy/notes/layout_rules|layout rules]] · [[specs/agentctl_legacy/notes/host_environment|HostEnvironment]] · [[specs/agentctl_legacy/notes/refactor_verify|refactor verify]].

## Goal

An environment read outside `workspace/data/` fails the structure test, so none comes back (A5).

## Do

- `direct_io_rules.dart`: add `RegExp(r'\bPlatform\.environment\b')` to the patterns; its token in the issue is `Platform.environment`.
- `test/core/layout/direct_io_rules_test.dart`: the two cases below, with A5's sources.

## Don't

- Don't exempt `lib/agentctl.dart` or `bin/`: `bin/` is not scanned, and the entry reads through `HostEnvironment`.
