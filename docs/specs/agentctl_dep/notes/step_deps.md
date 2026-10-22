---
tags:
  - spec-note
topic: agentctl_dep
kind: component
---
# step-deps

A human step's deps phase: `agentctl step-deps <topic> <CC-SS>`, `just step-deps TOPIC= STEP=`.

Where it lives: `stepDeps(ws, topic, id, repoFor:, sdk:)` → `Future<GateResult>` in
`tool/agentctl/lib/src/chain/presentation/step_deps.dart`; the command class
`StepDepsCommand` (a `GateCommand`, `@Injectable(as: AgentctlCommand)`) in
`tool/agentctl/lib/src/chain/presentation/commands/step_deps_command.dart`.

## Facts

- In order: the step is not human → `GateError("step-deps applies human steps; run-chain applies <id>'s")`;
  not `declaresDeps` → ok, summary `<id> declares neither deps: nor version:`; a commit with
  trailers `Topic: <topic>`, `Step: <id>`, `Phase: deps` exists → ok,
  `deps: and version: of <id> are already applied`; else
  [[specs/agentctl_dep/notes/deps_applier|DepsApplier]] `apply` (a Left → not ok,
  `deps: and version: of <id> could not be applied`, `data: {'tail': message}`), then
  `deps(ws, sdk: sdk, selfHosting: plan.selfHosting)` (its failing result is returned as is), then
  `repoFor(ws).commit(…)` with the deps phase's subject, a `CommitScope` whose `allowed` is the
  deps phase's scope and whose `include` stages only those paths (other changes stay unstaged),
  and trailers `Topic`, `Chain` (the id's `CC`), `Step`,
  `Phase: deps` → ok, `applied deps: and version: of <id>`.
- Commits locally; never pushes.

## Decisions

D2, D32.
