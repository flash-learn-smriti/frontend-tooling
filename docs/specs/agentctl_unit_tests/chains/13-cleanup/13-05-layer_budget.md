---
id: 13-05
title: "The layer budget, the time and the coverage"
packages: [tool/agentctl]
tdd: characterize
runner: human
decisions: [D8, D9, D17, D19]
read: []
files: []
tests:
  - file: tool/agentctl/test/test_layers_test.dart
    cases:
      - "no test file outside test/e2e calls chainRun( but agentctl_codegen_test.dart and trusted_root_test.dart (A24)"
      - "test/e2e declares exactly five test cases (A24)"
      - "each test/e2e file declares one test case (A24)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/test_layers_test.dart"
commit: "test(agentctl): hold the end-to-end layer to five smoke flows"
---
# 13-05 · The layer budget, the time and the coverage

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]] · [[specs/agentctl_unit_tests/notes/coverage_floor|coverage floor]].

## Goal

The end-to-end layer stays five smoke flows (A24), and the finished suite is measured once:
under 60 s (A26) and at least 88.2 % line coverage (A27).

## Do

- First `just step-deps TOPIC=agentctl_unit_tests STEP=13-05`.
- `test/test_layers_test.dart` walks `Directory('test')` (relative to `tool/agentctl`, as
  `test/structure_test.dart` reads the tree) and reads each `_test.dart` file's text but its
  own (it names the needle itself; or build it as `'chainRun' '('`). Case 1:
  the files outside `test/e2e/` whose text contains `chainRun(` are exactly the two allowed.
  Cases 2 and 3: count the lines matching `^\s*test\(` under `test/e2e/` — five in all, one
  per file. Every case passes after 13-04.
- Time (A26): on the 12-core dev machine, idle, `cd tool/agentctl && time dart test` with no
  coverage, three runs; note the median wall time.
- Coverage (A27): `just agentctl-coverage`; note the percentage.
- Write both values in the PR body and under **Non-functional requirements** in
  `docs/specs/agentctl_unit_tests/requirements.md` (one line each, with the date).

## Don't

- Don't skip, tag or delete tests to bring the time under 60 s. A median of 60 s or more is a
  finding: name the ten slowest files (`dart test --reporter json`) in the PR and stop.
- Don't loosen the counts in `test_layers_test.dart` to make it pass; a sixth end-to-end case
  is the finding.
