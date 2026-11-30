---
id: 02-02
title: An integration_test file takes at most four cases
packages: [tool/agentctl]
tdd: strict
decisions: [D3]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/step_size_rules.dart
stubs: |
  // lib/src/plan/domain/step_size_rules.dart (not a tdd-stub: a new constant only)
  const maxIntegrationCases = 4;
tests:
  - file: tool/agentctl/test/plan/domain/step_size_rules_test.dart
    cases:
      - "an integration_test file with 5 cases is over the limit of 4 (A3)"
      - "an integration_test file with 4 cases has no size issue (A3)"
      - "a test/ file with 6 cases still has no size issue (A3)"
      - "a characterize step with an integration_test file of 5 cases is over the limit of 4 (A3)"
      - "a characterize step with 7 cases in all is still over its total of 6 (A3)"
passes_at_red:
  - "an integration_test file with 4 cases has no size issue (A3)"
  - "a test/ file with 6 cases still has no size issue (A3)"
  - "a characterize step with 7 cases in all is still over its total of 6 (A3)"
exemplar: tool/agentctl/test/plan/domain/note_id_rules_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/plan/domain/step_size_rules_test.dart test/plan_format2_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): an integration_test file takes at most four cases"
---
# 02-02 · Four cases

Part of [[specs/agentctl_integration_test/plan|plan]] · [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].

## Goal

plan-check caps an integration file at four cases ([[specs/agentctl_integration_test/notes/a3_four_cases|A3]], [[specs/agentctl_integration_test/notes/d3_four_cases|D3]]).

## Do

- `step_size_rules.dart` `sizeIssues`: for every test file with `isIntegrationTest(file)` and more than
  `maxIntegrationCases` cases add exactly `<n> cases in <file>: an integration_test file takes at most 4`. This applies
  to `characterize` steps too; their 6-case total and the 6-case limit for other files stay.
- Create `test/plan/domain/step_size_rules_test.dart`. The rule lives in `sizeIssues`, not `stepIssues`: call
  `sizeIssues(ws, plan, step, const Budgets())` and assert on the size messages only. Build each `Step` with `Step.parse`
  (not `planStep`, which hard-codes `test/<id>_test.dart`) with `packages: [smriti]`, one `files:` entry and its
  `tests:` under `apps/smriti/integration_test/…`; the workspace is a `MemoryFileStore` as in the exemplar, with
  `apps/smriti/pubspec.yaml` and `apps/smriti/linux/CMakeLists.txt`.

## Don't

- Don't change verify rules; 02-03 does.
- Don't change `maxCases`.
