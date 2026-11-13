---
id: 01-04
title: tdd characterize in plan-check and the red verdict; fuzzProperty cases are visible
goal: G2
packages: [tool/agentctl]
tdd: strict
runner: human
workspace_red_ok: false
decisions: [D25, D26]
read: [tool/agentctl/lib/src/commands/red.dart, tool/agentctl/lib/src/commands/plan_check.dart, tool/agentctl/lib/src/dart_source.dart, tool/agentctl/test/dart_source_test.dart, tool/agentctl/test/_fixture.dart]
stubs: |
  // tool/agentctl/lib/src/spec.dart
  const tddModes = {'strict', 'behaviour', 'none', 'characterize'};
  // tool/agentctl/lib/src/commands/red.dart — the verdict red() now delegates to
  List<String> redProblems({
    required String tdd,
    required bool fix,
    required List<String> missing,
    required List<String> failing,
    required List<String> libChanges,
    required bool stubsDeclared,
    required int stubs,
  });
tests:
  - file: tool/agentctl/test/workflow_git_test.dart
    cases:
      - "plan-check accepts a characterize step with tests and no stubs (A49)"
      - "plan-check rejects a characterize step that declares stubs (A49)"
  - file: tool/agentctl/test/orchestrator_units_test.dart
    cases:
      - "characterize red passes when every case exists and passes (A47)"
      - "characterize red fails naming each failing case (A48)"
      - "characterize red fails naming a changed lib file (A49)"
      - "strict red still fails when no planned case fails"
  - file: tool/agentctl/test/dart_source_test.dart
    cases:
      - "testDeclarations finds fuzzProperty and property names"
verify: ["just agentctl-test"]
forbid: []
commit: "feat(agentctl): tdd characterize verdict; see fuzzProperty cases"
---
# 01-04 · `tdd: characterize` verdict

Part of [[specs/orchestrator_v3/plan|plan]] · goal G2 · mode defined in [[specs/orchestrator_v3/notes/characterize|characterize]].

## Goal

plan-check and the red gate know the characterize mode, and the check gate can find cases written as property tests.

## Do

- `spec.dart`: add `characterize` to `tddModes`.
- `plan_check.dart` `stepIssues`: a characterize step with non-empty `stubs` → `'tdd: characterize cannot declare stubs'`.
- `red.dart`: move the verdict into `redProblems`. For `characterize`: missing cases → problem; any failing case → `'characterize: N planned case(s) fail: <names>'`; any `libChanges` → `'characterize: lib file(s) changed: <paths>'`; never require a failing case or stubs. Other modes behave exactly as today. Add `data['characterize_failing']` (the failing case names).
- `dart_source.dart` `_testCall`: also match `fuzzProperty` and `property` calls, so `testDeclarations` (used by the check gate) sees property cases by their description.
- Fixtures: `stepFile(extra:)` is spliced before the closing `---` and needs a trailing `\n`; add a `stubs` parameter to `stepFile` (today it always emits `stubs:`) so the no-stubs case can be built.

## Don't

- Don't change the `tdd: none` path.
