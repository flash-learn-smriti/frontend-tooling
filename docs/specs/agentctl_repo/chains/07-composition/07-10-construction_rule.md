---
id: 07-10
title: "Construction rule"
packages: [tool/agentctl]
tdd: strict
decisions: [D16, D30]
read: []
files:
  - tool/agentctl/lib/src/core/layout/construction_rules.dart
stubs: |
  // tool/agentctl/lib/src/core/layout/construction_rules.dart
  const constructedOnlyInData = <String>{'Repo', 'Git', 'GhCli', 'GhBoard', 'ClaudeCli', 'IoShell',
    'GitRepository', 'GitHubRepository', 'BoardRepository', 'RunShLauncher'};
  /// Package-relative lib/ path → source. `<path>:<line>: constructs <Type>`.
  List<String> constructionIssues(Map<String, String> sources) => throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/core/layout/construction_rules_test.dart
    cases:
      - "a legacy file that calls Repo( is reported with its line (A8)"
      - "a data/ file and a core/di/ file may construct (A8)"
      - "lib/agentctl.dart and orchestrator/entry.dart may construct (A8)"
      - "the class's own constructor declaration is not a construction (A8)"
      - "generated files and comments are ignored (A8)"
      - "a name that only ends in a listed type (MyRepo() is not reported (A8)"
exemplar: tool/agentctl/test/core/layout/line_cap_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/core/layout/construction_rules_test.dart"
forbid: ['\bprint\(', 'import ''dart:io''']
commit: "feat(agentctl): construction rule"
---
# 07-10 · Construction rule

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/run_scope|run scope]].

## Goal

A pure check finds a class constructing an adapter outside the composition points (A8).

## Do

- Match `(?<![\w$])<Type>\(` on each line after `stripComments` (`lib/src/dart_source.dart`); skip `isGenerated` paths, `lib/src/core/di/**`, `lib/src/*/data/**`, `lib/agentctl.dart`, `lib/src/orchestrator/entry.dart`.
- In the file that declares `class <Type>`, a line whose trimmed text starts with `<Type>(` or `const <Type>(` is its declaration, not a construction; so is `super(` in a subclass.
- Issue text `<path>:<line>: constructs <Type>`; no I/O.

## Don't

- Don't wire it into `structure_test.dart` (07-11).
- No I/O.
