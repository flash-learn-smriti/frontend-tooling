---
id: 05-02
title: "DepsPhase"
packages: [tool/agentctl]
tdd: characterize
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/phases/deps_phase_test.dart
    cases:
      - "a step with deps: and version: runs pub remove then pub add in packages/demo, rewrites version: 0.2.0 and commits 'build(demo): 01-01 deps and version' with phase deps (A13)"
      - "dependencies are resolved after pub add and before the commit, whose scope allows only pubspec.lock and packages/demo/pubspec.yaml (A13)"
      - "appliesTo is true only for a step that declares deps: or version:, and isDone only once a deps commit of the step is in the chain (A13)"
      - "a failing pub add throws a non-overridable Halt at '01-01 deps' carrying pub's output, with no resolve and no commit (A13)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases/deps_phase_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for the deps phase"
---
# 05-02 · DepsPhase

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The deps phase's pub calls, order and halt are pinned on DepsPhase without a repository (A13).

## Do

- `deps_phase_test.dart`: DepsPhase (`lib/src/chain/presentation/phases/deps_phase.dart`,
  constructor :19) from a `RunUnit`'s `ctx`, `store`, `ws`; `committer` a MockCommitter
  (`commitPhase` returns a sha), `dependencies` a MockDependencies, `infra` a real
  `InfraRetry(clock: u.clock)`. Add the mocks to `mocks.dart`.
- DepsPhase builds its `DepsApplier` itself: drive it through `u.shell` (RecordingShell
  answering `flutter pub …`/`dart pub …`) over the memory store. Seed
  `/w/packages/demo/pubspec.yaml` (`version: 0.1.0`, a `dependencies:` entry `equatable:
  ^2.0.0`) and `/w/pubspec.lock`; the step is `planStep(1, 1, 'demo', version: '0.2.0', add:
  ['collection:^1.19.0'], remove: ['equatable'])` in a `planOf` plan given to `RunUnit(plan:)`.
- Order of calls: record pub calls on the shell and the resolve and commit calls on the mocks
  (`verifyInOrder` or a shared list).
- Every case passes on today's code; `test/chain/presentation/run/deps_applier_test.dart` already
  pins the applier itself.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/phases/deps_phase_test.dart`:

- "commits the step's deps and version as Agent-Phase deps before red (A1, A3)" → case 1
- "resolves dependencies after applying them and before the commit (A1)" → case 2
- "a step with neither key gets no deps commit (A4)" → case 3 (and 05-01)
- "a step whose deps commit exists runs no pub on a resumed run (A5)" → case 3
- "a failing pub add halts the step at deps with pub's output, no red and no override (A6)" → case 4
