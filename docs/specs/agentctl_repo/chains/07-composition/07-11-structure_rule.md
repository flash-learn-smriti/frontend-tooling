---
id: 07-11
title: "Structure test applies the construction rule"
packages: [tool/agentctl]
tdd: characterize
decisions: [D30, D27]
read: []
files: []
tests:
  - file: tool/agentctl/test/structure_test.dart
    cases:
      - "no lib file outside data/, core/di/ and the entry points constructs an adapter (A8)"
      - "claude.dart, repo.dart and github.dart are off the line-cap allowlist (A12)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart"
forbid: ['\bprint\(']
commit: "test(agentctl): structure test applies the construction rule"
---
# 07-11 · Structure test applies the construction rule

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

The real tree is held to the construction rule and the shrunk allowlist (A8, A12).

## Do

- Add the two cases to `test/structure_test.dart`, reading the real `lib/` tree as its other cases do: `constructionIssues` is empty, and `lineCapAllowlist` contains none of `lib/src/orchestrator/claude.dart`, `lib/src/orchestrator/repo.dart`, `lib/src/orchestrator/github.dart`.
- A failing case is a found defect: it halts for a human, never a test to loosen.

## Don't

- Don't change any `lib/` file.
- Don't edit the existing cases.
