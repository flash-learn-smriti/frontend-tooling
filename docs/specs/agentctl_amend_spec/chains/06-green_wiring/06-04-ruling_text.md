---
id: 06-04
title: "The ruling text, built from a dispute entry"
packages: [tool/agentctl]
tdd: strict
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/ruling_text.dart
stubs: |
  // lib/src/chain/presentation/phases/ruling_text.dart
  /// What follows a ruling the red-fix has acted on.
  const correctedNote = 'The test has been corrected accordingly.';
  /// The ruling text of one `disputes.json` entry
  /// `{dispute, ruling, amendment?}`.
  String rulingText(Map<String, Object?> entry) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/phases/ruling_text_test.dart
    cases:
      - "an entry without an amendment gives today's ruling text exactly (A17)"
      - "an entry with an amendment adds its sha8 and its summary (A17)"
      - "missing ruling fields render empty (A17)"
exemplar: tool/agentctl/test/plan/domain/version_steps_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/ruling_text_test.dart"
forbid: ['\bprint\(', 'dart:io']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): the ruling text of a dispute entry"
---
# 06-04 · Ruling text

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]].

## Goal

The ruling an agent reads can be rebuilt from the saved dispute entry, with the amendment when
there is one, so a resumed run gets it too (A17).

## Do

- `lib/src/chain/presentation/phases/ruling_text.dart`, a new file: `correctedNote` and
  `rulingText` of the stubs, exactly as the ruling text note gives them. `ruling` is the entry's
  `ruling` map, and `amendment` its optional `{sha, summary}` map.
- Tests pass map literals. The exact-text case compares against
  `'**test_wrong** (A3): r\n\ni'` for verdict `test_wrong`, authority `A3`, reasoning `r` and
  instructions `i`.
- The amendment case's sha is `abc12345deadbeef`, and the text ends with
  ``'\n\n**Amendment** (`abc12345`): s'``.

## Don't

- Don't append `correctedNote` inside `rulingText`: the green phase decides when (step 06-08).
- Don't use it in `green_phase.dart` yet: steps 06-07 and 06-08 do.
