---
id: 04-06
title: "The arbiter rules on an undeclared dependency"
packages: [tool/agentctl]
tdd: strict
decisions: [D13]
read: []
files:
  - tool/agentctl/prompts/arbiter.md
tests:
  - file: tool/agentctl/test/prompts_test.dart
    cases:
      - "the arbiter rules a dispute over an undeclared dependency from the step's deps: (A19)"
exemplar: tool/agentctl/test/chain/domain/chain_titles_test.dart
verify:
  - "cd tool/agentctl && dart test test/prompts_test.dart"
forbid: ['version bump']
commit: "feat(agentctl): the arbiter rules on undeclared dependencies"
---
# 04-06 · Arbiter

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

An implementer who disputes a missing dependency gets a ruling from the spec: a plan defect when
the planned behaviour needs it, the implementer's mistake when it doesn't (A19).

## Do

- `prompts/arbiter.md`: after the `verdict` list, add the paragraph "A dispute that the step needs
  a dependency its `deps:` does not declare is `spec_wrong` when the planned behaviour cannot be
  built without it (a human adds it to the plan), and `implementer_wrong` when it can — say how
  in `instructions`."
- One case added to `test/prompts_test.dart` (04-05's file): `arbiter.md` contains
  `` its `deps:` does not declare `` and `spec_wrong`.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't change the arbiter's verdict names or its schema in `roles.dart`.
