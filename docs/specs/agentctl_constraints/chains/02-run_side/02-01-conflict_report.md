---
id: 02-01
title: "A version-solving failure gets a conflict report"
packages: [tool/agentctl]
tdd: strict
version: 0.92.0
decisions: [D4, D5, D13, D14]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/solve_conflict.dart
stubs: |
  // lib/src/gates/domain/solve_conflict.dart (new)
  /// Whether [text] reports that pub could not solve the workspace.
  bool unresolvable(String text) => throw UnimplementedError('tdd-stub');

  /// The conflict report of a failed pub call in [dir] over [names]; null
  /// unless [output] is a version-solving failure.
  String? solveConflict(
    Workspace ws, {
    required String dir,
    required List<String> names,
    required String output,
  }) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/gates/domain/solve_conflict_test.dart
    cases:
      - "is null, and the text not unresolvable, for output without version solving failed (A5)"
      - "lists each other member's pubspec that names the package with its constraint, not the failing package's own (A5)"
      - "lists the root pubspec's dependency_overrides entry (A5)"
      - "says the conflict is transitive when no other pubspec lists the names (A5)"
      - "carries pub's output from its first Because line to the end, at most 40 lines (A5)"
      - "carries pub's last 15 lines when no line starts with Because (A5)"
exemplar: tool/agentctl/test/plan/domain/spec_frontmatter_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/gates/domain/solve_conflict_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): a conflict report for a version-solving failure"
---
# 02-01 · Conflict report

Part of [[specs/agentctl_constraints/plan|plan]] · [[specs/agentctl_constraints/notes/conflict_report|conflict report]] · [[specs/agentctl_constraints/notes/a5_conflict|A5]].

## Goal

A pure domain function turns a failed pub call's output into the conflict report, naming every other pubspec that pins the call's packages without parsing pub's prose (A5).

## Do

- New `lib/src/gates/domain/solve_conflict.dart` with `unresolvable` and `solveConflict`, producing the report exactly as the conflict-report note gives it: header, pins (or the transitive line), `pub:`, pub's text; lines joined by `\n`.
- Read pubspecs through `ws.exists`/`ws.read` and `loadYaml`; members from `ws.members()`. A missing or unparsable pubspec (root included) is skipped, so a workspace without a root pubspec reports the transitive line.
- Pub's text: find the first line whose `trim()` starts with `Because` and keep at most 40 lines from it; else `tail(output, 15)` (`workspace/domain/shell.dart`).
- Tests over `Workspace('/w', RecordingShell(), files: MemoryFileStore())` as the exemplar builds it; `dir` is `packages/demo`, `names` `[path]`. The pins case uses A5's root (`workspace: [packages/demo, packages/b, packages/c, packages/d]`, `dependency_overrides: {analyzer: ^13.3.0}`), `packages/b` listing `path: ">=1.8.0 <1.9.2"` under `dependencies`, `packages/c` listing `path: ^1.9.0` under `dev_dependencies`, `packages/d/pubspec.yaml` unparsable (`a: [`), and `packages/demo` listing `path: ^1.8.0`: exactly the `b` and `c` lines, no `demo`, `d` or `analyzer` line.
- The override case's root has `dependency_overrides: {path: ^1.9.0}` and no member lists `path`; the transitive case has no root `pubspec.yaml` at all. The 40-line case feeds a `Because` line plus 59 more and checks line 40 is in and line 41 is not.

## Don't

- Don't parse package names out of pub's `Because` sentence (D5).
- Don't call it from the applier yet: 02-02 does (`deps_applier_test.dart`).
