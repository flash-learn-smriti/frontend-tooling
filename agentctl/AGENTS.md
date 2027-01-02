# agentctl — agent guide

The deterministic gates and orchestrator for the plan → red → green → polish → review workflow.
A pure Dart package in this repo's workspace (`resolution: workspace`); no Flutter. It drives the
frontend and this repo alike: each host's `tooling.yaml` configures it.

## Read these when

Read the note before changing what it describes.

| Task | Note |
| --- | --- |
| Change what a gate checks or a verdict key | `docs/workflow/workflow_gates.md` |
| Add or reorder a phase, or read a trailer | `docs/workflow/workflow_phases.md` |
| Change what a `tdd:` mode does | `docs/workflow/workflow_tdd_modes.md` |
| Add a role, or change a model, tool or write scope | `docs/workflow/workflow_roles_and_models.md` |
| Change the escalation ladder or a budget | `docs/workflow/workflow_ladder.md` |
| Change who may dispute a test or gate, or when a dispute halts | `docs/workflow/workflow_disputes.md` |
| Change the plan-amender or its limits | `docs/workflow/workflow_amendment.md` |
| Change the chain review | `docs/workflow/workflow_review.md` |
| Change `deps:`, `version:` or the pubspec guard | `docs/workflow/workflow_dependencies.md` |
| Change a hook, the sandbox or a protected path | `docs/workflow/workflow_enforcement.md` |
| Change anything under self hosting or the trusted root | `docs/workflow/workflow_self_hosting.md` |
| Add a command, class or DI registration, or place a test | `docs/workflow/workflow_architecture.md` |

## Layout (`lib/src/`)

- **`core/`** — flat, not an area, no layers: `result.dart`, `infra_failure.dart`, `dart_source.dart`, `cli/` (the command base classes and runner), `di/` (with `chain_run_root.dart`), `layout/`.
  Core import rule: `core/di/` is the composition root and may import any area; `core/cli/` imports areas' `domain/` only; every other `core/` file imports no area.
- **Areas** — `plan`, `gates`, `chain`, `agents`, `github`, `workspace`, `reporting`, `feature` (`feature_start`,
  `feature_finish`, `publish_plan`, `rollback`, `chain_issue`, `local_env`, `local_env_files`). Each is
  split into `domain/`, `data/`, `presentation/`.
- **`chain/` holds the chain run** — entities in `chain/domain/`, `ChainRun` and its collaborators
  in `chain/presentation/` (`run/`, `phases/`, `agents/`, `gates/`, `review/`, `report/`). Add a
  phase as one file with `@LazySingleton(as: Phase, scope: 'run')`. New chain-run tests are unit tests on
  `RunUnit`; `test/support/chain_run_harness.dart` is for the smoke flows only.
- **Commands** — each is one class in `<area>/presentation/commands/<name>_command.dart`, registered
  with `@Injectable(as: AgentctlCommand)`, so a new command is a new file.
- **The environment** is read only through `HostEnvironment`, never `Platform.environment`.
- **The host** is read only through `HostProfile.current` (`workspace/domain/host_profile.dart`): the `agentctl:` section of the host's `tooling.yaml` plus the `paths:` section of this package's `config.yaml`, loaded once by `lib/agentctl.dart`. Never write a host path (`docs/`, `packages/`, `apps/`, `tool/agentctl`, a branch name, a `just` recipe) into code: add a key to the profile. The tooling root (where `prompts/`, `templates/`, `hooks/`, `sandbox/` and `config.yaml` live) is `AGENTCTL_HOME` or the running package, never derived from the host; `AGENTCTL_ROOT` overrides the host root. Tests that need another host call `useProfile` from `test/support/host_profiles.dart`.
- **Git** is run only through `GitRepositoryInterface`, never `ws.git`. Adapters (`IoHostEnvironment`,
  `GitRepository`) are built only from `data/`, `core/di/` and `lib/agentctl.dart`.

Import rules, inside an area: `domain/` imports neither `data/` nor `presentation/`;
`presentation/` never imports `data/`. Across areas: only the other area's `domain/`.

Placement: a `.dart` file in an area folder must sit under one of its three layers, and a folder
directly under `lib/src/` must be `core` or an area. Generated files
are exempt from the layout rules and the line cap.

The checks are pure functions over in-memory path → source maps in `lib/src/core/layout/`
(`importIssues`, `placementIssues`, `lineCapIssues`), applied to the real tree by
`test/structure_test.dart`. `tool/check_import_boundaries.sh` covers the layer half and scans
this package too.

## Line cap

Hand-written `lib/` files stay at or under 400 lines, with no exceptions (`lineCapIssues` in
`lib/src/core/layout/line_cap.dart`). Split a file in the change that would push it over.

## Errors

- `Failure` (`lib/src/core/failure.dart`) is a freezed sealed union — `process`, `fileSystem`,
  `parse`, `timeout`, `gate`, `infra` — with `message` and `transient`. `data/` and `domain/`
  return `Either<Failure, T>` (`fpdart`); add a case when an adapter needs one.
- `lib/src/core/failure_bridge.dart` crosses to the thrown types: `orThrow()` turns a `Failure`
  into a `GateError` (or an `InfraFailure` for retries exhausted), `fromThrown` turns either back.
- `Halt` (`lib/src/workspace/domain/repo.dart`) stays the chain's stop signal. There is still no
  `Failure` → `Halt` bridge; the feature that needs one adds it.

## Composition root

`configureDependencies(GetIt)` in `lib/src/core/di/injection.dart` (`@InjectableInit()`) is the
only place the container is configured; `bin/agentctl.dart` calls it once with the global
instance. Register by annotating a class (`@injectable`, `@lazySingleton`, `@module`) — never by
editing the root. Tests pass `GetIt.asNewInstance()`.

A command never looks a service up: it takes it as a named constructor parameter. Commands are built
before the run scope exists, so a service that needs a run comes as a `Provide<T>`
(`lib/src/core/provide.dart`), registered in `core/di/run_providers.dart` and called inside `gate()`.
`rootServices` (`core/di/root_services.dart`) hands the entry point its own. The dart:io adapters sit
in `workspace/data/io/`. Command tests build the command directly with `test/support/command_harness.dart`.

## Rules

1. **freezed** for entities, DTOs and `Failure`; **fpdart** `Either` out of `data/` and `domain/`.
2. **Generated files are committed** (`*.g.dart`, `*.freezed.dart`, `*.config.dart`; the analyzer
   excludes them). From the repo root run `dart run tool/agentctl/bin/gen.dart tool/agentctl`
   after changing an annotation, before your self-check — the orchestrator's own codegen runs only at the phase
   commit. Never put codegen in `verify:`. `bin/gen.dart` compiles only the gen command
   (`test/gen_entry_test.dart` pins its imports), so it runs while the rest of agentctl still
   references parts that aren't generated yet; `agentctl gen` does the same work but needs all of
   agentctl to compile.
3. **Tests** mirror `lib/src/` under `test/` (`test/core/failure_test.dart`); the older flat tests
   stay. Run one with `dart test <file>` from this directory. No `fuzzProperty` — `fuzz_support`
   depends on Flutter; pure functions get example cases.
4. **Versions are the plan's**: a feature's steps carry `version:` and `deps:` and the workflow writes them; a direct change outside the workflow bumps this package's `pubspec.yaml` by hand (`docs/guides/code_style.md#Versioning`).
5. The chain gate runs package tests on `ws_runner`'s `Scheduler`.
6. `ponytail:` marks a deliberate limitation — don't remove it in passing.
7. **Secrets come from secretspec**, never an env file
   (`docs/workflow/workflow_decisions.md`, W79). `SecretSet` (`feature/domain/secrets.dart`)
   reads the vault values with `secretspec export --reason`, and a failure, a warning or a
   report names keys only, never a value. A new CLI that can read a secret store goes on the
   deny list in `agents/domain/agent_settings.dart`, with a test.

## Before you finish

`dart analyze` and `dart test` clean here; `just lint` for the import boundaries.
