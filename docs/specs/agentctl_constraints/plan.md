---
tags:
  - spec
topic: agentctl_constraints
format: 4
---
# Agentctl constraints — plan

Requirement: [[specs/agentctl_constraints/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (`dependency_upgrades`).

Chains 01–02 are agent chains on `tool/agentctl` under `self_hosting: true` (D1). Chain 03 is a
[[specs/agentctl_constraints/notes/human_chain|human chain]] for `docs/` and `.claude/` and runs
last. Every agent run executes the trusted root, so this feature's own steps can't use
`upgrade:`; step 01-04's `add:` of `pub_semver` goes through today's deps phase.

- The entry and its rules: [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entry]],
  [[specs/agentctl_constraints/notes/package_deps|PackageDeps]],
  [[specs/agentctl_constraints/notes/package_baseline|PackageBaseline]].
- Applying it: [[specs/agentctl_constraints/notes/deps_applier|DepsApplier]],
  [[specs/agentctl_constraints/notes/deps_phase|DepsPhase]].
- When it can't resolve: [[specs/agentctl_constraints/notes/conflict_report|conflict report]],
  [[specs/agentctl_constraints/notes/plan_defect|plan defect]].

## Decisions

- [[specs/agentctl_constraints/notes/d1_self_hosting|D1 — self hosting]]
- [[specs/agentctl_constraints/notes/d2_grammar|D2 — upgrade grammar]]
- [[specs/agentctl_constraints/notes/d3_one_pub_add|D3 — one pub add]]
- [[specs/agentctl_constraints/notes/d4_plan_defect|D4 — any solve failure is a plan defect]]
- [[specs/agentctl_constraints/notes/d5_conflict_naming|D5 — naming the conflict]]
- [[specs/agentctl_constraints/notes/d6_semantic_equality|D6 — semantic equality]]
- [[specs/agentctl_constraints/notes/d7_plan_order|D7 — state in plan order]]
- [[specs/agentctl_constraints/notes/d8_amender_frozen|D8 — amender keeps upgrade:]]
- [[specs/agentctl_constraints/notes/d9_infra|D9 — outage stays infra]]
- [[specs/agentctl_constraints/notes/d10_remove_add|D10 — remove plus add stays legal]]
- [[specs/agentctl_constraints/notes/d11_no_static_check|D11 — no static conflict check]]
- [[specs/agentctl_constraints/notes/d12_no_issue|D12 — no spec-defect issue]]
- [[specs/agentctl_constraints/notes/d13_marker|D13 — detected by pub's text]]
- [[specs/agentctl_constraints/notes/d14_scan_rules|D14 — what the scan lists]]
- [[specs/agentctl_constraints/notes/d15_messages|D15 — messages]]
- [[specs/agentctl_constraints/notes/d16_chains|D16 — chains and versions]]
- [[specs/agentctl_constraints/notes/d17_coverage_floor|D17 — coverage floor]]
- [[specs/agentctl_constraints/notes/d18_docs|D18 — docs]]

## Facts found while planning

Paths are under `tool/agentctl/`.

- `test/plan/domain/deps_rules_test.dart:94-112` uses `upgrade:` as its example of an unknown
  `deps:` key; 01-02 rewrites it.
- `Step.deps` (`lib/src/plan/domain/entities/step.dart:117-125`) maps a one-package step's whole
  `deps:` to that package and keys a multi-package one by package; `_packageDeps` (`:163-172`)
  reads only `add` and `remove`. `declaresDeps` (`:128-129`) goes through `isEmpty` and gates the
  deps phase (`lib/src/chain/presentation/phases/deps_phase.dart:44`), `step-deps`
  (`lib/src/chain/presentation/step_deps.dart:28`) and `RunAccess.nextUnit`
  (`lib/src/chain/presentation/run/run_access.dart:148`).
- `DepEntry.parse` (`lib/src/plan/domain/entities/dep_entry.dart:16-26`) returns null for a `{`
  source or `override:`, strips `dev:`, and accepts a constraint `any`, `V`, `^V` or one or two
  comparators.
- `depsShapeIssues` and its messages: `lib/src/plan/domain/deps_rules.dart:16-98`. Workspace
  packages are the basenames of `ws.members()` (`lib/src/plan/domain/plan_rules.dart:82`).
- `depStateIssues` (`lib/src/plan/domain/dep_state_rules.dart:8-49`) seeds a name set from the
  baseline's `deps ∪ devDeps`, applies removes then adds, and lets `remove:` + `add:` of one name
  through. `PackageBaseline.fromPubspec` (`lib/src/plan/domain/entities/package_baseline.dart:20-43`)
  keeps names only; `test/plan/domain/entities/package_baseline_test.dart:18-31` compares a whole
  baseline, so 01-03 rewrites that case.
- `amendedDepsIssues` (`lib/src/plan/domain/amendment_rules.dart:56-76`) checks only `add` and
  `remove`; `amendableKeys` (`:27`) already holds `deps`. `prompts/plan-amender.md:26-27` states the
  add-only rule.
- `DepsApplier.apply` (`lib/src/chain/presentation/run/deps_applier.dart:28-84`) runs one
  `pub remove` and one `pub add` per package; on failure it restores the snapshot and returns a
  gate failure transient by `transientText`, whose patterns include `\b50[234]\b`
  (`lib/src/workspace/domain/retry.dart:21`).
- `DepsPhase.run` (`lib/src/chain/presentation/phases/deps_phase.dart:50-77`) catches `GateError`,
  which `InfraFailure` extends (`lib/src/core/infra_failure.dart:6`), so an exhausted retry becomes
  an ordinary halt. `ChainRun._run` reports the infra halt for an `InfraFailure`
  (`lib/src/chain/presentation/chain_run.dart:143-146`). `retryInfra` with a zero budget throws
  `InfraFailure` on the first transient failure (`retry.dart:78-85`).
- `stepDeps` (`lib/src/chain/presentation/step_deps.dart:48-57`) returns the could-not-be-applied
  summary; `test/chain/presentation/step_deps_test.dart:139-161` pins it with
  `version solving failed`, so 02-04 rewrites it. `test/chain/presentation/phases/deps_phase_test.dart:156-182`
  fails its add with the same text; 02-03 rewrites it.
- Pub, checked in a scratch workspace on Dart 3.13: `dart pub add path:^1.9.0` on an existing
  dependency prints `"path" is already in "dependencies". Will try to update the constraint.` and
  rewrites it in place. Without `dev:` it **moves** a dev dependency into `dependencies`. An
  unresolvable add exits 65, leaves the pubspec untouched and prints
  `Because b depends on path >=1.8.0 <1.9.2 and a depends on path ^1.9.2, version solving failed.`
- `pub_semver` 2.2.0 is in the root `pubspec.lock` as a transitive dependency; its
  `VersionConstraint.parse('^1.9.0') == VersionConstraint.parse('>=1.9.0 <2.0.0')` is true.
- The root `pubspec.yaml` has `dependency_overrides` (`analyzer: ^13.3.0`); workspace packages are
  listed bare (`design:`).
- The agentctl suite with coverage: 9852 of 10978 lines (89.74 %); 6 e2e cases failed under load
  and pass alone (`dart test test/e2e/`).

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.90.20 | 0.91.0 | 01-01 |
| tool/agentctl | 0.91.0 | 0.92.0 | 02-01 |
| tool/agentctl | 0.92.0 | 0.92.1 | 03-01 |

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-plan_check` | `plan-check` accepts and checks `upgrade:`; the amender keeps it | `tool/agentctl` |
| 02 | `chains/02-run_side` | The deps phase and `step-deps` apply upgrades and report a plan defect | `tool/agentctl` |
| 03 | `chains/03-human_docs` | Guides, workflow docs, skill and critic (human) | `tool/agentctl` |

**01 — plan check**

- `01-01-upgrade_list.md` — `deps:` reads an `upgrade:` list per package (A1).
- `01-02-upgrade_shape.md` — The shape of `upgrade:` entries (A2).
- `01-03-baseline_constraints.md` — The baseline keeps each dependency's constraint (A3).
- `01-04-same_constraint.md` — `sameConstraint` through `pub_semver` (A3).
- `01-05-upgrade_state.md` — Upgrades against the pubspec, in plan order (A3).
- `01-06-amender_upgrade.md` — The amender keeps the disputed step's `upgrade:` (A8).

**02 — run side**

- `02-01-conflict_report.md` — The conflict report of a solve failure (A5).
- `02-02-applier_upgrades.md` — Upgrades in the one `pub add`; the conflict report on failure (A4, A5).
- `02-03-phase_plan_defect.md` — The plan-defect halt; an outage stays infra (A6).
- `02-04-step_deps_plan_defect.md` — `step-deps` reports a plan defect (A7).

**03 — human docs**

- `03-01-planning_guide.md` — `planning.md`, the workflow docs and W76.
- `03-02-skill_and_critic.md` — The plan-feature skill and the plan-critic.

## Feature-wide rules

- Every agent step's `verify:` names its own test files; none runs the whole agentctl suite.
- New pure test files stay unit-level (`forbid_tests` against fixtures, temp dirs and processes).
- The self-hosted chain gate runs the whole agentctl suite with coverage, where 6 e2e cases have
  failed under load (see Facts). If a chain gate fails only on those, re-run the e2e folder alone to
  confirm, then re-run the chain with `RETRY=1`; the chain gate can't be overridden.
