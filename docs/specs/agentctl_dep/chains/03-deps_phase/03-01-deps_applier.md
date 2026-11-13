---
id: 03-01
title: "DepsApplier runs pub and writes the version"
packages: [tool/agentctl]
tdd: strict
version: 0.78.0
decisions: [D8, D11, D17, D20]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/deps_applier.dart
stubs: |
  // lib/src/chain/presentation/run/deps_applier.dart
  /// Applies a step's `deps:` and `version:` to the worktree; commits nothing.
  class DepsApplier {
    DepsApplier(this.ws, {this.sdk});
    final Workspace ws;
    /// The SDK whose `bin` goes first on PATH; PATH as is when null.
    final String? sdk;
    Future<Either<Failure, Unit>> apply(Step step) =>
        throw UnimplementedError('tdd-stub');
  }
tests:
  - file: tool/agentctl/test/chain/presentation/run/deps_applier_test.dart
    cases:
      - "removes, then adds every descriptor in one flutter pub add, in the package's directory (A1)"
      - "uses dart pub for a package without a Flutter dependency (A2)"
      - "rewrites only the version: line of the pubspec (A3)"
      - "runs nothing for a step with neither key (A4)"
      - "a failing pub add puts the pubspec and pubspec.lock back and returns pub's last lines (A6)"
      - "an outage-looking failure is transient (A6)"
exemplar: tool/agentctl/test/chain/presentation/run/dependencies_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/run/deps_applier_test.dart"
forbid: ['\bprint\(', 'Process\.run', "'checkout'"]
commit: "feat(agentctl): DepsApplier applies a step's deps: and version:"
---
# 03-01 · DepsApplier

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/deps_applier|DepsApplier]] ·
[[specs/agentctl_dep/notes/dep_entry|DepEntry]] · [[specs/agentctl_dep/notes/package_deps|PackageDeps]].

## Goal

One class turns a step's declarations into `pub remove`, `pub add` and a `version:` rewrite, and
undoes its partial work when pub fails (A1–A4, A6).

## Do

- `tool/agentctl/pubspec.yaml`: version `0.77.0` → `0.78.0` (this chain's only bump).
- `lib/src/chain/presentation/run/deps_applier.dart`: `DepsApplier` of the stubs, exactly as the
  DepsApplier note says (order of calls, `cwd`, `env`, the snapshot through `ws.files`, the
  Failure text and transience). Use `usesFlutter` (`lib/src/flutter_tests.dart`),
  `transientText` (`lib/src/orchestrator/retry.dart`) and `tail` as `deps.dart` does.
- Tests on `Fixture.create()` with a second `Workspace(f.dir.path, shell)` over a
  `RecordingShell()` (`test/support/recording_shell.dart`); assert `shell.calls` and
  `shell.cwds`. `demo` is Flutter; write `packages/pure/pubspec.yaml`
  (`'name: pure\nversion: 0.1.0\n'`) for the dart case. Steps from `Step.parse` with
  `packages: [demo]` and `deps: {add: ["collection:^1.19.0", "dev:fuzz_support"], remove: [equatable]}`
  → `flutter pub remove equatable`, then `flutter pub add collection:^1.19.0 dev:fuzz_support:any`.
- The version case compares the whole pubspec text before and after (`version: 0.2.0`). The
  failure case writes a root `pubspec.lock`, answers `pub remove` with a `shell.onCall` that
  rewrites both `packages/demo/pubspec.yaml` and `pubspec.lock` and succeeds, then answers
  `pub add` with exit 1 and 20 lines of output; both files must be byte-identical to before
  `apply`, the Left's message holds the last 15 lines, and no later call ran. The outage case answers
  with `Could not resolve host` → `transient` true.
- `tool/agentctl/pubspec.yaml`'s version must not change again in this chain.

## Don't

- Don't commit, push or run `agentctl deps` here; the deps phase does (03-02).
- Don't restore with git (`checkout`); write the snapshot back through `ws.files`.
- Don't register it in the container.
