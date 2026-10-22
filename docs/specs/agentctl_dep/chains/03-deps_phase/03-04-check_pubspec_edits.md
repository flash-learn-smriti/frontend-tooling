---
id: 03-04
title: "check reports pubspec files the agents changed"
packages: [tool/agentctl]
tdd: strict
decisions: [D12]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/check_gate.dart
  - tool/agentctl/lib/src/step_context.dart
tests:
  - file: tool/agentctl/test/check_gate_test.dart
    cases:
      - "reports a package pubspec.yaml the step's agents changed as pubspec_edits (A9)"
      - "reports a pubspec_overrides.yaml, and tool/agentctl/pubspec.yaml under self hosting (A9)"
      - "does not report a pubspec changed by a deps or a human commit (A9)"
      - "does not report pubspec.lock (A9)"
exemplar: tool/agentctl/test/chain/presentation/phases/check_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/check_gate_test.dart"
forbid: ['\bprint\(']
commit: "feat(agentctl): check reports pubspec files the agents changed"
---
# 03-04 · check reports pubspec edits

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]].

## Goal

The `check` gate names every `pubspec.yaml` or `pubspec_overrides.yaml` the step's agents
changed, and never one the orchestrator or a human changed (A9).

## Do

- `check_gate.dart`: `data['pubspec_edits']` and the problem text exactly as the pubspec guard
  note says, over `ctx.agentChanges()`; always present (an empty list when clean).
- `step_context.dart`: `agentChanges` leaves out commits that also carry `Phase: deps`, as it
  leaves out `Phase: human` ones; update its doc comment.
- Cases join the existing ones in `check_gate_test.dart` and use its helpers (`commitRed`,
  `ctx`, `agentctlStep`): an uncommitted `packages/demo/pubspec.yaml` edit; an untracked
  `packages/demo/pubspec_overrides.yaml`; `tool/agentctl/pubspec.yaml` under `agentctlStep()`.
  The same pubspec edit committed with trailers `Agent-Topic: topic`, `Agent-Step: 01-01` and
  `Agent-Phase: deps`, then with `human`. A root `pubspec.lock` change. The absence cases assert
  `r.data, containsPair('pubspec_edits', isEmpty)`, so a missing key fails.
- Existing cases that write a package pubspec ("a step that lists files: …" and "check ignores
  generated files and pubspec.yaml in tool/agentctl (A14)") keep their assertions; they now also
  get a `pubspec_edits` entry, which they don't assert.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't judge `pubspec.lock` or remove it from `alwaysAllowed` (D12).
- Don't change `CheckPhase`; 03-05 does.
