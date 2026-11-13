---
tags:
  - spec-note
topic: agentctl_dep
kind: rule
---
# pubspec guard

No agent writes a `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`.

## Facts

- The shared message core, in both hooks: `dependencies and versions are the plan's`.
- `pre_edit.sh`: a first `case` arm, before the `tool/agentctl/*` allow, matching
  `pubspec.yaml|*/pubspec.yaml|pubspec_overrides.yaml|*/pubspec_overrides.yaml|pubspec.lock`
  denies every role with: `dependencies and versions are the plan's: the workflow applied this
  step's deps: and version:. If the work needs a dependency the step doesn't declare, end with
  test_dispute naming it`. The test-writer's red allowlist loses its three pubspec patterns;
  `pubspec.lock` leaves the `packages/*|apps/*` allow arm.
- `pre_bash.sh`: `(get|add|remove|upgrade|downgrade)` and the same message, for every role.
- `post_edit.sh`: the pubspec `case` (and `self_pubspec`) is gone; `.dart` analysis stays.
- `check` (`lib/src/gates/presentation/check_gate.dart`): `data['pubspec_edits']` lists each
  agents' change whose basename is `pubspec.yaml` or `pubspec_overrides.yaml` (as
  `Change.toString()`), with the problem `pubspec files changed by agents: <paths>`.
  `pubspec.lock` is not judged (the orchestrator's own `pub get` rewrites it; `alwaysAllowed`
  keeps it). `CheckPhase._humanOnlyCheck` gains `pubspec_edits`: a halt, no fixer.
- `StepContext.agentChanges` skips `Agent-Phase: deps` commits as it skips `human` ones.
- The ground rules (`groundRules` in `lib/src/agents/domain/brief_fragments.dart`) replace
  "Editing a `pubspec.yaml` resolves dependencies for you." with: "Dependencies and versions
  are the plan's: the workflow applied the step's `deps:` and `version:` before you started, and
  no `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock` is yours to edit. If the work
  needs a dependency the step doesn't declare, end with `test_dispute` naming it. A **Do** bullet
  that bumps a version or edits a pubspec is the workflow's: skip it."

## Decisions

D12, D13, D14.
