---
id: 03-02
title: "A review batch's halves, and the diff of each"
packages: [tool/agentctl]
tdd: strict
decisions: [D29]
read: []
files:
  - tool/agentctl/lib/src/chain/domain/review_batches.dart
  - tool/agentctl/lib/src/chain/presentation/review/review_diffs.dart
stubs: |
  // lib/src/chain/domain/review_batches.dart
  /// [files] in two halves, in order, the first taking the odd one out.
  (List<String>, List<String>) halves(List<String> files) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/chain/presentation/review/review_diffs_test.dart
    cases:
      - "halves splits a batch's files in order, the first half taking the odd one (A28)"
      - "unitDiff of B2a and B2b is the diff of each half of batch 2 (A28)"
      - "unitDiff of B2c or B2ab gives '' (A28)"
      - "unitDiff of B2 is still the whole batch (A28)"
      - "over seeded random file lists the halves concatenate to the list and differ in length by at most one, the first never shorter (A28)"
passes_at_red:
  - "unitDiff of B2c or B2ab gives '' (A28)"
  - "unitDiff of B2 is still the whole batch (A28)"
exemplar: tool/agentctl/test/chain/presentation/review/review_diffs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/review/review_diffs_test.dart test/chain/domain/review_batches_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a review batch's halves and their diffs"
---
# 03-02 · Batch halves

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/review_split|review split]].

## Goal

A batch can be split the same way on every run, and the skeptic finds the diff of a half from
its id, as it does for a whole batch (A28).

## Do

- `review_batches.dart`: `halves` of the stubs. A list of `n` files gives the first `(n + 1) ~/ 2`
  and the rest.
- `review_diffs.dart`, `unitDiff`: a quality source matching `^B(\d+)([ab])?$` picks batch `i`;
  with `a` or `b` it is `diffOf(base, …)` of that half of it. Any other source gives `''`, as
  today.
- Tests extend the file's `unitDiff` quality case setup: a batch 2 of three files, whose halves
  are its first two files and its last.

## Don't

- Don't change `reviewBatches` or `qualityBatches`.
- Don't split a half again: ids have at most one letter.
