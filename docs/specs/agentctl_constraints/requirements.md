---
tags:
  - spec
topic: agentctl_constraints
status: In progress
created: 2026-11-09
issue: "[#267](https://github.com/flash-learn-smriti/smriti-frontend/issues/267)"
estimate_steps: 14
estimate_days: 2
self_hosting: true
coverage_floor: 89.7
planned_steps: 10
planned_days: 1
---
# Agentctl constraints

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-11-09 |
| **Last updated** | 2026-11-09 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.6.0+3 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#267](https://github.com/flash-learn-smriti/smriti-frontend/issues/267) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/flash-learn-smriti/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_constraints` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_constraints` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_constraints` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Plan check | Done | 6 | — |
| 02 | Run side | Ready for review | 4 | 2026-11-09 |
| 03 | Human docs | Pending | 2 | — |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

`deps:` gains a third list, `upgrade:`, of `<package>: <constraint>` entries for a
package the step's pubspec already lists in `dependencies` or `dev_dependencies`;
tightening, loosening and raising a constraint are all this one list. `plan-check`
rejects an entry whose package is absent, whose constraint equals the current one, that
names a non-pub.dev source, or that also appears in `add:` or `remove:` of the same
step. The `deps` phase applies it with `dart pub add` or `flutter pub add`
`<package>:<constraint>` (which rewrites the constraint in place), resolves through
`agentctl deps`, and commits it in the step's `Agent-Phase: deps` commit. The
workspace resolves as one, so a constraint another package pins can make the upgrade
unresolvable: that halts the step before red as a plan defect, never an infra retry,
with pub's output and the conflicting package named in the halt report. Leaves out a
workspace-wide `pub upgrade` or major-version sweep: one package and one constraint per
entry, like every other `deps:` change.

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. A step's `deps:` takes an `upgrade:` list of [[specs/agentctl_constraints/notes/upgrade_entry|upgrade entries]], beside `add:` and `remove:`, per package in a multi-package human step.
2. `plan-check` rejects an `upgrade:` entry with a `dev:` prefix, without a real constraint, with a non-pub.dev source, naming a Flutter SDK or workspace package, or naming a package that `add:` or `remove:` of the same step also names.
3. `plan-check` rejects an upgrade of a package the step's package does not depend on (from pub.dev), or to a constraint semantically equal to the current one — the [[specs/agentctl_constraints/notes/package_baseline|PackageBaseline]]'s, as changed by earlier steps in plan order.
4. The deps phase and `just step-deps` apply upgrades in the same `pub add` as the adds, keeping each package in its pubspec section, and commit them in the step's `Agent-Phase: deps` commit.
5. A `pub` call whose output says `version solving failed` is a [[specs/agentctl_constraints/notes/plan_defect|plan defect]]: never retried, never an infra halt, reported with a [[specs/agentctl_constraints/notes/conflict_report|conflict report]] that names the other pubspecs pinning the package and quotes pub.
6. An exhausted pub outage in the deps phase is reported as the infra halt, not as a deps halt.
7. The plan-amender may not change `upgrade:` in the disputed step.
8. `planning.md`, the workflow docs, the plan-feature skill and the plan-critic describe `upgrade:`.

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about, one behaviour note each (template
     `spec_behaviour`), listed here as one link per note. The planner derives the rest with you,
     and every step's tests trace back to one of these. Number them A1, A2, ... -->

- [[specs/agentctl_constraints/notes/a1_parsing|A1 — upgrade: is parsed]]
- [[specs/agentctl_constraints/notes/a2_shape|A2 — plan-check checks the shape of upgrade:]]
- [[specs/agentctl_constraints/notes/a3_state|A3 — plan-check checks upgrade: against the pubspec, in plan order]]
- [[specs/agentctl_constraints/notes/a4_applier|A4 — the applier sends upgrades in the one pub add]]
- [[specs/agentctl_constraints/notes/a5_conflict|A5 — a solve failure names what pins the package]]
- [[specs/agentctl_constraints/notes/a6_phase|A6 — the deps phase halts a plan defect]]
- [[specs/agentctl_constraints/notes/a7_step_deps|A7 — step-deps reports a plan defect]]
- [[specs/agentctl_constraints/notes/a8_amender|A8 — the amender keeps the disputed step's upgrade:]]

## States

- No `upgrade:` key: everything behaves as today.
- Upgrade-only step: the deps phase runs (one `pub add`) and commits; a step with neither key still writes no deps commit.
- Resolvable upgrade: the constraint is rewritten in place; pub may move the locked version.
- Unresolvable: halt before red, pubspecs and lock put back, no commit. Re-running without a plan change repeats the halt (halt memory); fix the step's `deps:` and re-run.
- Pub outage: retried as today; when the budget is spent, the infra halt.

## Breakpoints

None — tooling only.

## Deletions and replaced behaviour

- `deps_rules_test.dart`'s case that used `upgrade:` as its example of an unknown key now uses `pin:`.
- Plan-check texts `only add: and remove: lists of strings` and `changing a constraint is out of scope` are replaced (see D15 in the plan).
- `step-deps`'s summary for a `version solving failed` changes to the plan-defect one; the deps phase's halt reason for it too.
- `planning.md`'s "changing an existing constraint is out of scope" is removed.

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- `tool/agentctl` line coverage stays at or above `coverage_floor` minus 0.5.
- At most one `pub add` call per package per step; a solve failure makes no retry.

## Out of scope

- A workspace-wide `pub upgrade`, `pub upgrade --major-versions` or any sweep: one package, one constraint per entry.
- Detecting the conflict in `plan-check` (intersecting constraints across members).
- Moving a package between `dependencies` and `dev_dependencies` through `upgrade:` (remove + add still does it).
- Changing the root pubspec's `dependency_overrides` or a package's `environment: sdk:` constraint.
- A `spec-defect` issue for a plan-defect halt; the plan-amender raising a constraint mid-step.
- Rewriting older specs' notes that state the add-only rule.

## Wireframes

None.

## Open questions

None left — settled in planning.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
