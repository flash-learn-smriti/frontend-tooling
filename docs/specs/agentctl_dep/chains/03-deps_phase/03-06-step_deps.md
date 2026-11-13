---
id: 03-06
title: "step-deps applies a human step's declarations"
packages: [tool/agentctl]
tdd: strict
decisions: [D2, D31, D32]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/step_deps.dart
  - tool/agentctl/lib/src/chain/presentation/commands/step_deps_command.dart
stubs: |
  // lib/src/chain/presentation/step_deps.dart
  /// A human step's deps phase: apply, resolve, commit with the deps trailers.
  Future<GateResult> stepDeps(
    Workspace ws,
    String topic,
    String id, {
    required RepoFor repoFor,
    String? sdk,
  }) => throw UnimplementedError('tdd-stub');
  // lib/src/chain/presentation/commands/step_deps_command.dart
  @Injectable(as: AgentctlCommand)
  class StepDepsCommand extends GateCommand {
    @override
    String get name => 'step-deps';
    @override
    String get description =>
        "apply a human step's deps: and version:, committed like the deps phase";
    @override
    Future<GateResult> gate() => throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/step_deps_test.dart
    cases:
      - "applies a human step's version and commits it with the deps trailers (A18)"
      - "a second run reports it already applied and commits nothing (A18)"
      - "a step with neither key reports nothing to apply (A18)"
      - "refuses an agent step (A18)"
      - "a failing pub add leaves the pubspec as it was and is not ok (A6, A18)"
exemplar: tool/agentctl/test/chain/presentation/run/dependencies_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/step_deps_test.dart test/core/cli/command_table_test.dart test/agentctl_dispatch_test.dart"
forbid: ['\bprint\(', "'push'", '\bCommitter\b', '\bChainRun\b']
commit: "feat(agentctl): step-deps applies a human step's deps: and version:"
---
# 03-06 · step-deps

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/step_deps|step-deps]] ·
[[specs/agentctl_dep/notes/deps_applier|DepsApplier]] · [[specs/agentctl_dep/notes/deps_phase|deps phase]].

## Goal

A human applies a human step's declarations with one command that does what the deps phase
does, including the commit (A6, A18).

## Do

- `step_deps.dart`: `stepDeps` of the stubs, in exactly the order and with the summaries the
  step-deps note gives. Find an existing deps commit with
  `repoFor(ws).gitRepository.trailerCommits({'Topic': …, 'Step': …, 'Phase': 'deps'})`. Commit
  with `repoFor(ws).commit(subject:, trailers:, scope:)`, using the deps phase's subject and a
  `CommitScope` whose `allowed` is the deps phase's scope and whose `include` stages only paths in
  it, so unrelated changes stay in the tree. Resolve with `deps(ws, sdk: sdk, selfHosting: plan.selfHosting)`.
- `step_deps_command.dart`: `StepDepsCommand` of the stubs; `gate()` returns
  `stepDeps(workspace, arg(0, 'topic'), arg(1, 'step'), repoFor: GetIt.instance<RepoFor>())`.
  Regenerate and commit `lib/src/core/di/injection.config.dart`
  (`dart run tool/agentctl/bin/gen.dart tool/agentctl`).
- Test-writer: in `test/core/cli/command_table_test.dart` add `'step-deps': _none` to `_rows`,
  make the count 32 (`hasLength(32)`, and the case is renamed to "the container registers
  exactly the 32 commands of the CLI (A2)"), and add `'step-deps'` to the plan, reporting and
  agents `expectOptions` list. In `test/agentctl_dispatch_test.dart` add `'step-deps'` to `_commands`.
- Tests on `Fixture.create()` with `Workspace(f.dir.path, RecordingShell(passThrough: (exe, _) => exe == 'git'))`.
  `repoFor` builds `Repo(ws, git: gitFor(ws), read: ws.read)` as `chainParts` does. Before the
  first commit of the setup, write `.gitignore` with `.dart_tool/`; then write
  `.dart_tool/hooks_runner/shared/sqlite3/download-1/lib.so` (empty) as `test/deps_test.dart` does,
  so `deps()`'s `seedNativeAssets` finds its cache. plan.md is
  format 3 with `| demo | 0.1.0 | 0.2.0 | 01-01 |`, and both fixture steps get `runner: human`,
  01-01 also `version: 0.2.0`. Then: the commit's trailers (`Agent-Chain: 01`,
  `Agent-Phase: deps`) and `demo` at `0.2.0`; a second call leaves HEAD unchanged; 01-02 →
  `declares neither`; an agent 01-01 → `GateError`; with `deps: {add: ["collection:^1.19.0"]}`
  and `pub add` answered by a `shell.onCall` that rewrites `packages/demo/pubspec.yaml`, then
  returns exit 1 → not ok, pubspec bytes as before the call, HEAD unchanged.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't push, and don't call `run-chain` code (`Committer`, `ChainRun`).
- Don't accept agent steps: run-chain applies theirs.
