---
id: 01-25
title: "refactor case names, assertions and test selection"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D19, D20]
read: ["tool/agentctl/lib/src/dart_source.dart"]
files:
  - tool/agentctl/lib/src/refactor_cases.dart
stubs: |
  // tool/agentctl/lib/src/refactor_cases.dart
  Map<String, int> caseNames(Map<String, String> testSources);
  int assertionTotal(Map<String, String> testSources);
  List<String> lostCases(Map<String, int> before, Map<String, int> after);
  List<String> testsToRun({required Map<String, String> testSources, required Map<String, String> libSources, required Set<String> changedLib, required Set<String> changedTests, required String packageName});
tests:
  - file: tool/agentctl/test/refactor_cases_test.dart
    cases:
      - "caseNames counts test and fuzzProperty names and ignores groups (A25)"
      - "lostCases is empty when a case moved to another file under the same name (A25)"
      - "lostCases names a renamed case, ignores an added one, and names x when two x became one (A25, A26)"
      - "assertionTotal drops when a test body is emptied (A29)"
      - "testsToRun picks modified tests and tests importing a changed or deleted lib file (A27)"
      - "testsToRun follows lib exports so a barrel importer is picked (A27)"
exemplar: tool/agentctl/test/dart_source_test.dart
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/refactor_cases_test.dart"]
forbid: []
commit: "feat(agentctl): refactor case snapshot and test selection"
---
# 01-25 · refactor case names, assertions and test selection

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

## Goal

The pure core of [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]]: what was lost or weakened, and what to run.

## Do

- New `refactor_cases.dart`: `caseNames(Map<String, String> testSources)` → `Map<String, int>` of `testDeclarations` names whose callee is not `group`; `assertionTotal(testSources)` sums `assertionCount`.
- `lostCases(before, after)`: each name whose count dropped, sorted.
- `testsToRun(…)`: modified tests that exist, plus tests whose `import` (package URI or relative) reaches a changed or deleted lib file directly or through `export`s inside lib.

## Don't

- Don't follow `import`s inside lib, only `export`s.
