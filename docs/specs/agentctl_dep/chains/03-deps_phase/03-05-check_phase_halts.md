---
id: 03-05
title: "A pubspec edit halts the check without a fixer"
packages: [tool/agentctl]
tdd: strict
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/phases/check_phase.dart
tests:
  - file: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
    cases:
      - "a check that reports pubspec_edits halts the step without a fixer (A9)"
      - "a check that reports only a forbid match still goes to the fixer"
passes_at_red: ["a check that reports only a forbid match still goes to the fixer"]
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/phases/check_phase_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): a pubspec edit by agents halts the step"
---
# 03-05 · The check phase halts

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

No agent repairs a pubspec edit: the run halts for a human, and the halt is not overridable (A9).

## Do

- `check_phase.dart`: add `'pubspec_edits'` to `_humanOnlyCheck` and to its doc comment.
- Tests in `check_phase_test.dart`, scripted with `FakeGates` as the file's other cases are: a
  `check` result `ok: false` with `pubspec_edits: ['M packages/demo/pubspec.yaml']` → the run
  halts (exit 1, `labels [agent:halted]`), its halt record (`paths.halt('01')`) has
  `overridable: false`, and no `fixer` launch is recorded; one with only
  `forbidden: ['/x/ matches: y']` → a `fixer` launch.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't make the halt overridable or change `gate_override.dart`.
