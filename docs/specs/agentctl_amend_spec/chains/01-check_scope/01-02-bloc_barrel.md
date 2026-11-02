---
id: 01-02
title: "A barrel.dart beside a listed file is in the step's scope"
packages: [tool/agentctl]
tdd: strict
decisions: [D23]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/files_scope.dart
  - tool/agentctl/lib/src/gates/presentation/check_gate.dart
stubs: |
  // lib/src/gates/domain/files_scope.dart
  /// Whether `files:` ([files]) covers a change to [path]: listed, or a
  /// `barrel.dart` in the directory of a listed file.
  bool coveredByFiles(List<String> files, String path) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/domain/files_scope_test.dart
    cases:
      - "a listed file is covered (A21)"
      - "a barrel.dart in the directory of a listed file is covered (A21)"
      - "a barrel.dart in another bloc's directory is not covered (A21)"
      - "a barrel.dart in a parent or a child directory of a listed file is not covered (A21)"
      - "an unlisted file beside a listed one is not covered (A21)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/gates/domain/files_scope_test.dart test/check_gate_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "fix(agentctl): a bloc barrel beside a listed file needs no listing"
---
# 01-02 · Bloc barrel

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/agent_changes|agent changes]].

## Goal

A step that lists `…/deck_form_bloc/deck_form_bloc.dart` may export a new event from the
`barrel.dart` beside it without a halt, as `planning.md` already promises (A21).

## Do

- `lib/src/gates/domain/files_scope.dart`, a new file: `coveredByFiles` of the stubs. A path is
  covered when `files` contains it, or its `p.posix.basename` is `barrel.dart` and its
  `p.posix.dirname` equals the dirname of an entry of `files`.
- `check_gate.dart`, the `outsideFiles` list: replace `!step.files.contains(c.path)` by
  `!coveredByFiles(step.files, c.path)`.
- Tests call `coveredByFiles` on literal paths under
  `packages/feature_deck/lib/src/presentation/bloc/`, such as `deck_form_bloc/barrel.dart`
  against `[…/deck_form_bloc/deck_form_bloc.dart]`.

## Don't

- Don't exempt any other file name, or a barrel no listed file sits beside.
- Don't change the package barrel rule in `_handWritten`.
