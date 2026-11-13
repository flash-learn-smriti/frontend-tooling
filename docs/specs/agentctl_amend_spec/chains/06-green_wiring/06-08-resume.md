---
id: 06-08
title: "A resumed green keeps its ruling and runs a pending red-fix"
packages: [tool/agentctl]
tdd: strict
decisions: [D12, D19]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/green_phase.dart
stubs: |
  // lib/src/chain/presentation/phases/green_phase.dart — not a tdd-stub:
  // `run` keeps its signature and reads the step's last dispute entry first.
tests:
  - file: tool/agentctl/test/chain/presentation/phases/green_phase_test.dart
    cases:
      - "a step whose last commit is amend red-fixes with the last entry's ruling text before the first climb (A16)"
      - "with no dispute entry the pending red-fix's text names the amend commit's sha8 (A16)"
      - "a resumed green seeds its ruling with the last entry's text and the corrected note for test_wrong and an amended spec_wrong (A17)"
      - "for implementer_wrong and a refused spec_wrong the seeded ruling has no corrected note (A17)"
      - "a step with no dispute entry starts with an empty ruling section (A17)"
      - "a green entry followed by a later gate entry seeds the green entry's ruling text (A32)"
passes_at_red:
  - "a step with no dispute entry starts with an empty ruling section (A17)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/green_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a resumed green keeps its ruling"
---
# 06-08 · Resume

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/green_phase|GreenPhase]] · [[specs/agentctl_amend_spec/notes/ruling_text|ruling text]] ·
[[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]].

## Goal

An interrupted run loses neither the red-fix an amendment needs nor the ruling the implementer
works from (A16, A17).

## Do

- `green_phase.dart`, at the start of `run`: `entry` is the last element of
  `records.disputes()[s.id]` whose `dispute` has no `gate` key, or null: a gate dispute's ruling
  was for the test-writer or the fixer (D19).
- `ruling` starts as `null` without an entry. With one, it is `rulingText(entry)`, plus
  `'\n\n$correctedNote'` when the verdict is `test_wrong`, or `spec_wrong` with an `amendment`.
- When `lastFor(s.id)?.phase == 'amend'`, await `redFix` before the loop. Its text is
  `rulingText(entry)`, or with no entry `'The step was amended in <sha8>; correct the tests to
  it.'`, where `<sha8>` is the first 8 characters of that commit's sha. This holds only while the
  step has a red commit and no green one; an amend after green answered the check gate (A32).
- Tests seed `disputes.json` through `RunRecords.saveDisputes`, and commit `red` before `amend`
  with `u.commit`. The no-note case asserts the ruling section equals `rulingText(entry)`
  exactly, so today's empty section fails it. They read the ruling section from the brief the `MockLadder` is given, by calling
  the captured `brief` function with rung 1.

## Don't

- Don't resume an interrupted red-fix agent session: out of scope (D12).
- Don't change the dispute count: it already comes from `disputes.json`.
