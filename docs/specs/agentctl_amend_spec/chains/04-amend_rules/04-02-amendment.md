---
id: 04-02
title: "Amendment, parsed from the plan-amender's result"
packages: [tool/agentctl]
tdd: strict
decisions: [D3, D10]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/entities/amendment.dart
stubs: |
  // lib/src/plan/domain/entities/amendment.dart
  @freezed
  abstract class Amendment with _$Amendment {
    const factory Amendment({
      required String summary,
      required Map<String, String> edits,
    }) = _Amendment;
    /// The plan-amender's structured result, or the refusal reason.
    static Either<String, Amendment> fromResult(Map<String, Object?> result) =>
        throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/plan/domain/entities/amendment_test.dart
    cases:
      - "cannot_amend is refused with its summary (A12)"
      - "amended with no edit is refused (A12)"
      - "an edit with an empty path is refused (A12)"
      - "two edits of one path are refused, naming the path (A12)"
      - "two good edits parse in order with the summary (A12)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/entities/amendment_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): parse the plan-amender's amendment"
---
# 04-02 · Amendment

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/amendment|Amendment]] · [[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

The plan-amender's answer becomes an `Amendment` or the exact refusal reason the halt will name
(A12).

## Do

- `lib/src/plan/domain/entities/amendment.dart`: `Amendment` of the stubs, freezed.
  `fromResult` reads `status`, `summary` (a missing one is `''`) and `edits`, a list of maps with
  `path` and `content`.
- Return the `Left` texts of the amendment limits' refusal reasons, checked in this order:
  `status` is not `amended`; no edit; an empty path; a repeated path. A missing `content` is
  `''`.
- Keep the edits in the order given (a `LinkedHashMap`, Dart's default map).
- Regenerate and commit its freezed part (`dart run tool/agentctl/bin/gen.dart tool/agentctl`
  from the repo root).
- Tests call `Amendment.fromResult` on map literals, such as
  `{'status': 'cannot_amend', 'summary': 'needs a Decision', 'edits': []}`, and compare the whole
  `Left` text.

## Don't

- Don't validate the edits' contents here: the limits are steps 04-03 to 04-08.
- Don't throw on a malformed result: every problem is a `Left`.
