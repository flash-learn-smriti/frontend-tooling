---
id: 02-04
title: "Read each package's pubspec at the merge-base with dev"
packages: [tool/agentctl]
tdd: strict
decisions: [D4, D23]
read: []
files:
  - tool/agentctl/lib/src/plan/domain/package_baselines.dart
stubs: |
  // lib/src/plan/domain/package_baselines.dart
  /// Each package a step of [plan] names, from its pubspec at
  /// `git merge-base HEAD origin/dev` (HEAD when that fails).
  Future<Map<String, PackageBaseline>> packageBaselines(Workspace ws, Plan plan) =>
      throw UnimplementedError('tdd-stub');
tests:
  - file: tool/agentctl/test/plan/domain/package_baselines_test.dart
    cases:
      - "reads a package's pubspec at the merge-base with origin/dev, not HEAD (A16)"
      - "falls back to HEAD without origin/dev (A16)"
      - "keys the app by its step name smriti (A16)"
      - "leaves out a package with no pubspec at the base (A16)"
exemplar: tool/agentctl/test/workspace/data/repositories/git_repository_refs_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/plan/domain/package_baselines_test.dart"
forbid: ['\bprint\(', "'fetch'"]
commit: "feat(agentctl): read the plan's baselines at the merge-base with dev"
---
# 02-04 · Package baselines

Part of [[specs/agentctl_dep/plan|plan]] · [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]].

## Goal

The plan's versions are measured from `dev`, not from a feature branch that earlier chains
already bumped (A16).

## Do

- `lib/src/plan/domain/package_baselines.dart`: `packageBaselines` of the stubs, exactly as the
  PackageBaseline note says: `ws.git(['merge-base', 'HEAD', 'origin/dev'])`, else `'HEAD'`;
  per distinct package of every step, `ws.packageDir(name)`, then
  `ws.git(['show', '$base:$dir/pubspec.yaml'])`, then `PackageBaseline.fromPubspec`; leave out a
  package whose dir is unknown, whose show fails or whose pubspec doesn't parse.
- Tests on `Fixture.create()` (`demo` at `0.1.0`, `apps/smriti` at `1.2.3+4`), loading the plan
  with `Plan.load(f.ws, 'topic')`. With `origin/dev`: a bare origin
  (`git init -q --bare`, `git remote add origin`), `git push -q origin HEAD:dev`,
  `git fetch -q origin`, then commit `demo` at `0.2.0` → `0.1.0`. Without an origin, the same
  commit → `0.2.0`.
- The smriti case writes 01-02 with `packages: [smriti]` and commits it → `1.2.3+4` under
  `'smriti'`. The new-package case pushes `dev`, then commits `packages/fresh/pubspec.yaml` and
  01-02 with `packages: [fresh]` → no `'fresh'` key.
- `tool/agentctl/pubspec.yaml`'s version must not change in this step.

## Don't

- Don't put this in `plan/presentation/`: preflight (`chain`) and publish-plan (`feature`) may
  import only `plan/domain/`.
- Don't fetch: plan-check uses whatever `origin/dev` the checkout has.
