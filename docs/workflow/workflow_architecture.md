---
title: Architecture
aliases:
  - architecture
  - agentctl architecture
  - orchestrator architecture
tags:
  - workflow
status: current
related:
  - "[[agentic_workflow]]"
  - "[[workflow_chain_run]]"
  - "[[workflow_phases]]"
  - "[[workflow_gates]]"
---
# Architecture

How `tool/agentctl`, the Dart package behind every `just` recipe of the workflow, is put together. Read it before you change the orchestrator; the behaviour it implements is in the notes linked from [[agentic_workflow#Where to read next]]. The layout, the import rules, the line cap and the composition-root rules are in `tool/agentctl/AGENTS.md`, which loads for agents working in the package. This note does not repeat them.

## Areas

`lib/src/` holds `core` and eight areas. Each area splits into `domain/`, `data/` and `presentation/`, and holds only the layers it needs.

- **`core`** is flat, not an area. It holds `Result` and `GateError`, `Failure`, the command base classes and `AgentctlRunner` (`cli/`), the composition root (`di/`) and the pure layout checks (`layout/`).
- **`plan`** reads and checks the spec folder: `Plan`, steps, the rules `plan-check` applies, the amendment limits and the versions table. See [[workflow_amendment]] and [[workflow_dependencies]].
- **`gates`** is every gate: `red`, `green`, `polish`, `check`, `quick`, `snap`, `bench`, the chain gate and `docs-check`, with their sandbox launcher and the verdict types. See [[workflow_gates]].
- **`chain`** is the chain run: its entities (`RunContext`, `RunState`, `Ledger`, `StatePaths`), `ChainRun` and the collaborators in [[#A chain run in code]]. See [[workflow_chain_run]] and [[workflow_phases]].
- **`agents`** is what launches and briefs a model: the `Role` table, `StepBrief`, `AgentRunner` and its `claude -p` adapter, and the sandbox settings. See [[workflow_roles_and_models]].
- **`github`** is `gh`: the `GitHubRepositoryInterface` and `BoardRepositoryInterface` with their repositories, the `gh` datasource and the workflow labels. See [[workflow_git_and_github]].
- **`workspace`** is the worktree and everything on the machine: `Workspace`, `Repo`, `GitRepositoryInterface`, `Shell`, `FileStore`, `HostEnvironment`, `Clock`, `InfraRetry`, the trailers and `TrustedRoot`. See [[workflow_resumability]] and [[workflow_self_hosting]].
- **`reporting`** turns a run into numbers: `estimates`, run notes and run stats. See [[workflow_reporting_and_docs]].
- **`feature`** is the lifecycle around chains: `feature-start`, `publish-plan`, `publish-milestone`, `feature-finish`, `rollback`, `restack` and the local environment files. See [[workflow_git_and_github]].

Other code reaches git only through `GitRepositoryInterface` and the environment only through `HostEnvironment`; the adapters sit in `data/` and are built at the composition root.

## A chain run in code

`ChainRun` is the run. It is a `@LazySingleton(scope: 'run')` and is handed its collaborators; each one does one job of [[workflow_chain_run]]:

| Class | Job |
| --- | --- |
| `Preflight` | the checks before anything runs, and the restack |
| `StepPipeline` | runs each step through every `Phase` that applies, in `order` |
| `Phase` | one phase of a step: `RedPhase`, `GreenPhase`, `SnapPhase`, `PolishPhase`, `CheckPhase`, `DepsPhase` ([[workflow_phases]]) |
| `Ladder`, `LadderAttempt` | climbing the rungs of [[workflow_ladder]] around a phase's agent and gate |
| `GateRunner`, `ChainGate` | running the gates in the sandbox, and the chain gate |
| `Arbiter`, `GateDisputes`, `SpecDisputes` | rulings on disputes ([[workflow_disputes]]) |
| `PlanAmender` | the plan amendment ([[workflow_amendment]]) |
| `ReviewPipeline`, `Skeptic`, `FindingFixer` | the chain-end review ([[workflow_review]]) |
| `WrapUp` | the end of the chain: the report, the PR and the board |
| `HaltReporter`, `BudgetGuard` | stopping, and the budgets of [[workflow_ladder#Budgets]] |

Most collaborators read the run through the `RunAccess` mixin: `RunContext` (the chain's fixed inputs) and `RunStateStore` (the state that changes as it runs).

A run has its own **`run` DI scope**. The command first builds the hand-made parts of a run (workspace, retry, ledger, trusted root, the sandbox and the launcher), then `withRunScope` pushes the scope and registers the workspace, shell and `InfraRetry`. `pushChainRunScope` registers the rest by hand: the context, the state store and the adapters that need run values (git, GitHub, `Repo`, the `AgentRunner`, the `Gates`, the status file, the clock). Everything annotated `scope: 'run'` is resolved from it, so a `Phase` registered `@LazySingleton(as: Phase, scope: 'run')` is found by `StepPipeline` through `getAll<Phase>()`. The scope is popped when the run ends, and the composition is in `chain_run_root.dart` and `run_scope.dart` under `core/di/`.

## Commands

Every `agentctl` subcommand is an `AgentctlCommand`, a class registered with `@Injectable(as: AgentctlCommand)` in the `presentation/commands/` folder of its area. `AgentctlRunner` is given all of them, adds each to a `CommandRunner` and turns the outcome into an exit code. `dispatch` prints one JSON error line and returns 2 for an unknown command, bad usage or a `GateError`. A command that prints a verdict extends `GateCommand`, which calls `gate()`, writes the report file and returns 0 when the `GateResult` is ok and 1 when it is not ([[workflow_gates]]).

## Adding a phase, gate, command or role

- **A command**: add a class extending `AgentctlCommand` in the area's `presentation/commands/` and annotate it. Nothing registers it by hand.
- **A gate**: write the check in the `gates` area and wrap it in a `GateCommand` (registered as any command is). For the chain run to call it, add a `GateCall` variant whose `toArgs` gives its argv: the run passes that to `Gates.run`, which runs the compiled `agentctl` in the gate sandbox with a timeout from `Budgets.gateTimeout` (a workspace gate belongs in `Budgets.workspaceGates`). Document its verdict keys in [[workflow_gates]].
- **A phase**: add one `Phase` class under `chain/presentation/phases/` annotated `@LazySingleton(as: Phase, scope: 'run')`. Its `order` places it, `appliesTo` says which steps get it and `isDone` lets a re-run skip it. A phase that commits needs its trailer value in `phases` ([[workflow_resumability]]) and a row in [[workflow_phases]].
- **A role**: add a `Role` to `roles`, with its prompt under `tool/agentctl/prompts/`, its tools, write scope and result schema, and give it a start rung ([[workflow_ladder#Start rungs]]). Update [[workflow_roles_and_models]].

After changing an annotation, regenerate the committed `*.config.dart` files as `tool/agentctl/AGENTS.md` says.

## Tests

- **Unit tests** mirror `lib/src/` under `test/`. A chain-run collaborator is tested alone on `RunUnit`, built from `test/support`: a context, state and state files over memory.
- **Smoke flows** are the end-to-end tests in `test/e2e/`. Each runs a whole chain against a real git fixture with a bare `origin`, through `ChainRunHarness`'s `chainFixture` and `chainRunScope`, which build the run scope as `runChainCommand` does.
- **Fakes** in `test/support` replace everything outside the repository: `FakeRunner` (scripted agents), `FakeGates` (gates that pass unless told to fail), `FakeGitHub`, `FakeBoard`, `FakeClock`, plus recording and throwing doubles of the shell and GitHub.
- New chain-run tests are unit tests on `RunUnit`; the harness is for the smoke flows only.

`just agentctl-test` runs the suite, and the chain gate runs it when a chain changes `tool/agentctl` under self hosting ([[workflow_self_hosting#Chain gate]]).

## In the code

- `ChainRun`, `StepPipeline`, `Phase`, `Ladder`, `ReviewPipeline`, `WrapUp` are the run; `RunAccess` is how they read it; `runChainCommand` builds it.
- `configureDependencies`, `withRunScope`, `pushRunScope` and `pushChainRunScope` are the composition.
- `AgentctlRunner`, `AgentctlCommand` and `GateCommand` are the commands.

## Why

- The code decides every transition ([[agentic_workflow#Requirements]]): the run is plain classes over interfaces, so every collaborator can be tested with fakes and no model.
- Design notes: [[specs/agentctl_workflow_doc/notes/d11_architecture|the architecture note and AGENTS.md]].
