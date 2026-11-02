---
id: 04-04
title: "An amendment keeps every frontmatter key but tests, deps, files and passes_at_red"
packages: [tool/agentctl]
tdd: strict
decisions: [D4]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/amendment_rules.dart
stubs: |
  // lib/src/plan/domain/amendment_rules.dart
  /// The frontmatter keys an amendment may change; their own rules judge them.
  const amendableKeys = {'tests', 'deps', 'files', 'passes_at_red'};
  /// One issue per frontmatter key outside [amendableKeys] whose value
  /// differs between [before] and [after], or that only one of them has.
  List<String> amendedKeyIssues(Step before, Step after) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/amendment_rules_test.dart
    cases:
      - "an edit of the body, tests: cases, files: and passes_at_red: has no key issue (A7)"
      - "a changed stubs: is refused (A7)"
      - "a changed packages: is refused (A7)"
      - "a changed key outside the amendable ones, such as verify:, is refused (A7)"
      - "an added or a removed key is refused (A7)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/amendment_rules_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): an amendment keeps the step's other frontmatter keys"
---
# 04-04 · Amended keys

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

An amendment can't touch `stubs:`, `packages:` or any key outside `tests`, `deps`, `files` and
`passes_at_red` (A7).

## Do

- `lib/src/plan/domain/amendment_rules.dart`: add `amendableKeys` and `amendedKeyIssues` of the
  stubs. Compare `before.fields` and `after.fields` key by key with
  `const DeepCollectionEquality().equals`, imported from
  `package:freezed_annotation/freezed_annotation.dart` (which re-exports it). Skip the
  `amendableKeys`, and emit the key issue of the amendment limits in the order the note gives,
  with `<path>` being `after.path`.
- Add to `test/plan/domain/amendment_rules_test.dart` the source the later rule steps reuse: a
  top-level `const _source`. It is a step file with `id`, `title`, `packages: [tool/agentctl]`,
  `tdd`, `stubs`, `files` (two entries), `passes_at_red` (one case), `verify`, `tests` (two
  files, two cases each), `deps` (one `add:`, one `remove:`) and a body with an H1, a `Part of`
  line, `## Goal`, `## Do` and `## Don't`. Beside it go `Step _parse(String source, {String path
  = 'docs/specs/topic/chains/01-a/01-02-a.md'})` and `String _edit(String from, String to)`,
  which is `_source.replaceFirst(from, to)` and fails the test when `from` is absent.
- One case per key, plus one adding `bench: []` and one dropping `verify:`.

## Don't

- Don't import `package:collection` directly: agentctl doesn't depend on it.
- Don't compare raw text: two spellings of one YAML value (flow and block lists) are the same
  value.
- Don't judge `tests`, `deps`, `files` or `passes_at_red` here: steps 04-05 and 04-06 do.
