---
id: 05-06
title: "An amendment's added deps are applied and committed first"
packages: [tool/agentctl]
tdd: strict
decisions: [D7, D8]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/agents/plan_amender.dart
stubs: |
  // lib/src/chain/presentation/agents/plan_amender.dart — not a tdd-stub:
  // `apply` keeps its signature and gains the deps commit.
tests:
  - file: tool/agentctl/test/chain/presentation/agents/plan_amender_test.dart
    cases:
      - "an added dep runs pub add for just that entry in the step's package (A15)"
      - "dependencies resolve and a deps commit stages only the pubspecs before the amend commit (A15)"
      - "an edit adding no dep runs no pub and makes only the amend commit (A15)"
      - "a failing pub add writes the step file back, commits nothing and is refused (A15)"
passes_at_red:
  - "an edit adding no dep runs no pub and makes only the amend commit (A15)"
exemplar: tool/agentctl/test/chain/presentation/phases/deps_phase_test.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos lib && dart test test/structure_test.dart test/chain/presentation/agents/plan_amender_test.dart"
forbid: ['\bprint\(', 'pub get']
forbid_tests: ['Fixture\.create\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "feat(agentctl): apply the deps an amendment adds"
---
# 05-06 · Amended deps

Part of [[specs/agentctl_amend_spec/plan|plan]] · [[specs/agentctl_amend_spec/notes/plan_amender|PlanAmender]] · [[specs/agentctl_amend_spec/notes/amend_sequence|amend sequence]] ·
[[specs/agentctl_amend_spec/notes/amendment_limits|amendment limits]].

## Goal

A missing dependency is amendable: the disputed step's new `add:` entries are in the package
before the red-fix runs, committed apart from the spec (A15).

## Do

- `plan_amender.dart`, in `apply` after the plan-check passes: when the edits hold `s.path`,
  `added` is `addedDeps(Step.parse(s.path, before[s.path]!), Step.parse(s.path, a.edits[s.path]!))`.
- When `added` is not empty, run `DepsApplier(ws, sdk: sdk).apply(d)` inside
  `infra.run('pub add', …)`, as `DepsPhase` does. `d` is `Step(path: s.path, fields: {'id': s.id,
  'packages': s.packages, 'deps': …}, body: '', issues: const [])`, its `deps` being
  `{'add': added[pkg]}` for a one-package step and `{pkg: {'add': list}}` per package otherwise.
  Then `dependencies.resolve('${s.id} amend')`.
- Then commit with subject `'build${scopeOf(s)}: ${s.id} amended deps'` and
  `trailersFor('deps', step: s.id)`. The scope allows, and includes, only `pubspec.lock` and
  `'$d/pubspec.yaml'` for each `d` of `dirsOf(ws, s)` (`step_scope.dart`). The amend commit
  follows.
- A `Left` from `DepsApplier` writes every `before` entry back and returns the deps refusal reason
  of the amendment limits, with `f.message`.
- Tests: as step 05-05, plus `MockDependencies`. Answer `pub add` on `u.shell` as
  `deps_phase_test.dart` does. Assert the order of the two `commitPhase` calls with
  `verifyInOrder`; stub `commitPhase` with `body: any(named: 'body')` (the exemplar doesn't), and pass a
  real `InfraRetry(clock: u.clock)` as the exemplar does. The added entry is `collection:^1.19.0`, written into 01-02's new content as
  `deps:\n  add: ["collection:^1.19.0"]`.

## Don't

- Don't run the deps phase or re-apply the step's whole `deps:` or `version:`: only the new
  entries.
- Don't put the pubspecs in the amend commit: the check gate's pubspec guard skips only `deps`
  commits (D7).
