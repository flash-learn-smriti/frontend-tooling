---
title: Dependencies
aliases:
  - dependencies
  - deps phase
  - pubspec guard
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_phases]]"
  - "[[workflow_enforcement]]"
  - "[[workflow_gates]]"
---
# Dependencies

The plan owns every dependency and version; no agent edits a pubspec. A step's `deps:` and `version:` reach the pubspecs in the [[workflow_phases#deps|deps phase]], before any agent runs, and hooks and the `check` gate keep agents out of them. [[planning#Dependencies and versions]] is the grammar a plan writes; this note says what the run does with it.

## The deps phase

Runs first in a step that declares `deps:` or `version:`, per package the step names. The orchestrator runs `pub remove` for the `remove:` names, then one `pub add` holding the `upgrade:` entries (a dev dependency stays in its section) and the `add:` entries. It uses `flutter` in a Flutter package and `dart` in any other, outside the agent sandbox, because agents have no network. A failing pub call puts the pubspecs and the lock back. A version-solving failure halts as a plan defect naming the pinning pubspecs; a transient failure is retried ([[workflow_resumability]]). Then it rewrites `version:`, resolves with `agentctl deps` and commits only the step's `pubspec.yaml` files and `pubspec.lock` as `Agent-Phase: deps`. A [[workflow_amendment|plan amendment]] that adds a dependency to the disputed step runs the same apply.

## Versions

A `version:` is the package's new version; the deps phase writes it over the `version:` line of the package's `pubspec.yaml`. The plan picks it, on the chain's first step that names the package, and lists it in `## Versions` ([[planning#Dependencies and versions]]). An agent never bumps a version: a **Do** bullet that says to is skipped.

## The pubspec guard

Agents write no `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`:

- `pre_edit.sh` denies the write, and `pre_bash.sh` blocks `pub get`, `add`, `remove`, `upgrade` and `downgrade` (and `packages get`) through `flutter` or `dart`.
- The `check` gate halts, without a fixer, on a pubspec file in the agents' diff ([[workflow_gates#check]]).
- An agent that needs a dependency the step does not declare ends with a `test_dispute` naming it; the hook message says so.
- Before every gate and every `pub get`, the orchestrator runs `pubspecProblems` against `HEAD`. A pubspec naming a source agents may not add halts the chain.

## What agentctl deps accepts

`agentctl deps` validates the pubspecs, then runs `flutter pub get` outside the sandbox, and never before the validation finds nothing wrong. It accepts only:

- a version constraint,
- `sdk: flutter` or `sdk: dart`,
- `workspace: true`,
- a `path:` that resolves inside `packages/` or `apps/`.

It refuses a changed root pubspec, a new `dependency_overrides` section, any `pubspec_overrides.yaml` that differs from `HEAD`, and a pubspec it cannot parse. Under self hosting `tool/agentctl` is read like a package.

## Human steps

A human step has no deps phase run for it. Apply its `deps:` and `version:` yourself first, with `just step-deps TOPIC=<topic> STEP=<CC-SS>` (both are needed) or `agentctl step-deps <topic> <CC-SS>`. It refuses an agent step, does nothing for a step that declares neither, skips a step whose `deps` commit exists, and otherwise applies, resolves and commits as the deps phase does.

## In the code

- `DepsPhase` (`chain/presentation/phases/deps_phase.dart`) and `DepsApplier` (`chain/presentation/run/deps_applier.dart`) run the phase; `stepDeps` (`chain/presentation/step_deps.dart`) is the human step's.
- `deps` and `pubspecProblems` (`gates/domain/deps.dart`) are `agentctl deps` and its validation; `Dependencies` (`chain/presentation/run/dependencies.dart`) runs the resolve and checks the SDK first.
- The `pubspec_edits` key of the check verdict is in `_humanOnlyCheck` (`chain/presentation/phases/check_phase.dart`).
- `hooks/pre_edit.sh` and `hooks/pre_bash.sh` hold the denials.

## Why

- An agent that edited a pubspec could pull any dependency in and bump versions inconsistently; a plan that names both is reviewable before any agent runs ([[workflow_decisions#W75: The plan owns dependencies and versions|W75]]). Agents have no network, so the orchestrator resolves ([[workflow_decisions#W59: Agents have no network; the orchestrator resolves dependencies|W59]]). A plan may move a constraint it owns ([[workflow_decisions#W76: A plan may change a constraint it owns|W76]]).
