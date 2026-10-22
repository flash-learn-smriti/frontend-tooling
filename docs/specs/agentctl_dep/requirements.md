---
tags:
  - spec
topic: agentctl_dep
status: In progress
created: 2026-10-22
issue: "[#263](https://github.com/Shakleen/smriti-frontend/issues/263)"
estimate_steps: 18
estimate_days: 2
self_hosting: true
planned_steps: 25
planned_days: 3
---
# Agentctl dep

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-10-22 |
| **Last updated** | 2026-10-22 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.5.9+0 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#263](https://github.com/Shakleen/smriti-frontend/issues/263) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-agentctl_dep` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_dep` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_dep` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Declarations | Done | 5 | — |
| 02 | Plan check rules | Done | 8 | — |
| 03 | Deps phase | Done | 6 | — |
| 04 | Agent guards | Ready for review | 6 | 2026-10-22 |
| 05 | Human docs | Pending | 3 | — |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Today an agent edits a package `pubspec.yaml` to add a dependency or bump the version,
and the post-edit hook resolves it through `agentctl deps`. After this, no agent writes
any `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`: the pre-edit hook denies
every role, the `check` gate halts on one in the agents' diff like a protected path,
the pre-bash deny for `pub add` names the new way, and the hook's pubspec branch is
removed. A step declares its dependency changes in its frontmatter: `deps:` with `add:`
and `remove:` lists of `<package>: <constraint>`, a `dev:` prefix for a dev dependency,
a bare workspace package name allowed, nothing else (`plan-check` rejects path, git or
hosted sources, overrides and a non-pub.dev name; a `characterize` step in a package
without `fuzz_support` must add it). Versions are the plan's too: the first step of a
chain that touches a package carries `version: <new>` for that package (the app's
form is `major.minor.patch+build`, and the build number must grow as well), and
`plan.md` lists every one in a Versions table (`| Package | From | To | Step |`) that
`/plan-feature` writes with the patch, minor or major choice the code style guide
asks for. `plan-check` rejects a chain whose first step on a package lacks `version:`,
a later step of the same chain that repeats it, a version not greater than the
previous chain's (the current pubspec for chain 01, so the plan's versions rise
chain by chain), a malformed one, and a table that disagrees with the steps. A new
`deps` phase runs before red as the step's first phase, on a new `Phase` file plus one
registration: the orchestrator runs `flutter pub add` or `dart pub add` (by whether
the package depends on the Flutter SDK) with `--dev` where asked, `pub remove` for
removals, writes the step's `version:` into the pubspec, resolves through
`agentctl deps` as today, and commits the result with an `Agent-Phase: deps` trailer,
so a resume reads it from the trailers and a step with neither `deps:` nor `version:`
writes no commit. The implementer and test-writer prompts lose their version-bump and
dev-dependency instructions; the quality reviewer stops judging bumps. A dependency
the step does not declare is a plan defect: the agent disputes it, and the arbiter
rules on the spec as for any dispute. Applies to `tool/agentctl/pubspec.yaml` under
self-hosting too, retiring the pubspec hook branch `agentctl_self_hosting` extended,
and to human steps, which carry `version:` and `deps:` the same way. Leaves out
changing an existing constraint.

## Functional requirements

Notes: [[specs/agentctl_dep/notes/deps_declaration|deps declaration]],
[[specs/agentctl_dep/notes/version_rules|version rules]],
[[specs/agentctl_dep/notes/versions_table|Versions table]],
[[specs/agentctl_dep/notes/package_baseline|baseline]], [[specs/agentctl_dep/notes/format_3|format 3]],
[[specs/agentctl_dep/notes/deps_phase|deps phase]],
[[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]],
[[specs/agentctl_dep/notes/step_deps|step-deps]].

1. A step declares dependency changes in `deps:` (`add:` and `remove:`, per package on a
   multi-package step) and its package's new version in `version:`.
2. `plan-check` validates both, and plan.md's Versions table, for `format: 3` plans only;
   a format-2 step that uses either key is rejected.
3. Each package's version rises exactly one semver step per chain (patch, minor or major; the
   app's build number by one), measured from the pubspec at the merge-base with `origin/dev`.
4. Adding a package that is already a dependency, or removing one that isn't, is rejected
   (changing a constraint is out of scope); a `characterize` step in a Flutter package without
   `fuzz_support` must add `dev:fuzz_support`.
5. A new `deps` phase, before red, applies a step's declarations with `pub remove`/`pub add`
   and a `version:` rewrite, resolves through `agentctl deps`, and commits with
   `Agent-Phase: deps`; a step with neither key gets no phase and no commit.
6. No agent writes a `pubspec.yaml`, `pubspec_overrides.yaml` or `pubspec.lock`: the pre-edit
   hook denies them, the pre-bash hook denies `pub add|remove|get|upgrade|downgrade`, the
   post-edit hook no longer resolves, and `check` halts on an agents' pubspec change.
7. Briefs and prompts lose their version-bump and dev-dependency instructions; an undeclared
   dependency is disputed and the arbiter rules from the spec.
8. `agentctl step-deps <topic> <CC-SS>` (`just step-deps`) applies a human step's declarations
   the same way.
9. The guides, the plan-feature skill, plan-critic and every package guide describe the new
   rules; agents are no longer told to bump versions.

## Acceptance examples

The deps phase is the one in FR5; `demo` is a Flutter package at baseline `0.1.0`, the app is at
`0.5.9+0`.

- **A1** — Given a Flutter package step with `deps: {add: ["collection:^1.19.0", "dev:fuzz_support"], remove: [equatable]}`,
  when the deps phase runs, then it runs `flutter pub remove equatable`, then
  `flutter pub add collection:^1.19.0 dev:fuzz_support:any` in the package's directory, then
  `agentctl deps`, and makes one commit with `Agent-Phase: deps` holding the pubspec and
  `pubspec.lock`, before red.
- **A2** — Given a `tool/agentctl` step adding `pub_semver:^2.2.0`, when the deps phase runs, then
  it runs `dart pub add pub_semver:^2.2.0` in `tool/agentctl` (no Flutter SDK dependency there).
- **A3** — Given a step with `version: 0.2.0` and no `deps:`, when the deps phase runs, then only
  the pubspec's `version:` line changes (`version: 0.2.0`, every other byte the same) and it is
  committed with `Agent-Phase: deps`.
- **A4** — Given a step with neither `deps:` nor `version:`, when the chain runs, then there is no
  deps phase and no deps commit, and the next unit is its red (or green) as today.
- **A5** — Given a deps commit for 01-01 exists, when the run resumes, then the deps phase is
  skipped and the next unit is `01-01/red`.
- **A6** — Given `pub add` fails, when the deps phase runs, then the pubspec and `pubspec.lock`
  are put back as they were and the run halts at `01-01 deps` with the last 15 lines of pub's
  output; an output that looks like an outage is retried first, as `pub get` is;
  `OVERRIDE=01-01/deps` is refused.
- **A7** — Given any writer role, when it edits `packages/*/pubspec.yaml`,
  `*/pubspec_overrides.yaml`, `pubspec.lock` or (under self hosting) `tool/agentctl/pubspec.yaml`,
  then `pre_edit.sh` denies it with a message that the dependencies and versions are the plan's
  and that an undeclared one is a `test_dispute`; the test-writer's red allowlist has no pubspec.
- **A8** — Given any role, when it runs `flutter` or `dart pub add|remove|get|upgrade|downgrade`,
  then `pre_bash.sh` denies it with the same message; when an agent saves a pubspec,
  `post_edit.sh` runs nothing, and a `.dart` edit is still analyzed.
- **A9** — Given an agents' commit of step 01-02 that changed `packages/demo/pubspec.yaml`, when
  `check` runs, then it reports the file under `pubspec_edits` and the run halts with no fixer
  and no override; the same change in a deps or a human commit is not reported, and neither is
  `pubspec.lock`.
- **A10** — Given a format-3 plan, when `plan-check` reads `deps:`, then it rejects
  `foo:{path: ../foo}`, a git or hosted source, `override:foo:1.0.0`, `Foo`, `flutter_test`,
  `collection` (no constraint), `collection:any`, `design:^7.0.0` (a workspace package with a
  constraint), a key other than `add:`/`remove:` and a `remove:` entry with a constraint, and
  accepts `collection:^1.19.0`, `dev:mocktail:^1.0.0`, `design` and `dev:fuzz_support`.
- **A11** — Given a format-3 plan, when a step adds a package the baseline already depends on, or
  one an earlier step added, or removes one that is no dependency, then `plan-check` rejects it;
  removing a package an earlier step added is accepted.
- **A12** — Given a `characterize` step in a Flutter package with no `fuzz_support` (at the
  baseline or added earlier), when it doesn't add `dev:fuzz_support`, then `plan-check` rejects it;
  it is accepted when it adds it, when an earlier step did, and in a pure Dart package.
- **A13** — Given chain 01 on `demo`, then a first step without `version:` is rejected, a later
  step of the chain that sets one is rejected, `0.2` is malformed and `0.1.0 → 0.3.0` skips a step;
  `0.1.1`, `0.2.0` and `1.0.0` are accepted; chain 02 is measured from chain 01's version.
- **A14** — Given the app at `0.5.9+0`, then `0.5.10+1` is accepted and `0.5.10+0` and `0.5.10`
  are rejected; a package version without a build number may not gain one.
- **A15** — Given plan.md's `## Versions` table with a row `| demo | 0.1.0 | 0.2.0 | 01-01 |`,
  then `plan-check` rejects a step version with no row, a row with no step, a row whose `To`
  differs from its step's `version:`, a `From` that isn't the previous row's `To` (the baseline
  for a package's first row), and a step version with no table at all.
- **A16** — Given chain 01's deps commit already moved `demo` to `0.2.0` on the feature branch,
  when `plan-check`, `publish-plan` or preflight runs, then chain 01's `0.1.0 → 0.2.0` is still
  accepted, because the baseline is each pubspec at `git merge-base HEAD origin/dev` (HEAD when
  there is no `origin/dev`).
- **A17** — Given a human step naming `design` and `core`, then `version: {design: 7.16.0, core: 2.9.0}`
  and `deps: {design: {add: [...]}}` are read per package, and a scalar `version:` or a top-level
  `add:` on it is rejected.
- **A18** — Given human step 05-01 declares `version:`, when `agentctl step-deps agentctl_dep 05-01`
  runs, then it applies it as the deps phase would and commits with `Agent-Topic`, `Agent-Chain`,
  `Agent-Step` and `Agent-Phase: deps`; a second run reports it already applied and commits
  nothing; a step with neither key reports nothing to apply; an agent step is refused.
- **A19** — Given a test-writer, implementer or quality-reviewer brief, then none asks for a
  version bump or a pubspec change; the ground rules say the workflow applied `deps:` and
  `version:` and that an undeclared dependency is a `test_dispute`; the arbiter prompt rules
  such a dispute `spec_wrong` when the planned behaviour needs the dependency.

## States

Not a UI change. The run states: a step with declarations (deps phase runs, one commit), without
(no phase), already applied (skipped on resume), failed (halt, tree restored).

## Breakpoints

Not applicable.

## Deletions and replaced behaviour

- `post_edit.sh`'s pubspec branch (and with it the `agentctl_self_hosting` extension for
  `tool/agentctl/pubspec.yaml`) and the edit-hook and `deps_test.dart` cases that pin it.
- The test-writer's pubspec allowlist at red in `pre_edit.sh`, and `pubspec.lock` as an
  editable path.
- "Apply the step's `pubspec.yaml` bullets" in the red brief; "Editing a `pubspec.yaml` resolves
  dependencies for you" in the ground rules; the version-bump lines of the implementer,
  test-writer and quality-reviewer prompts.
- Every "Bump `version:`" instruction to agents: root rule 6, `code_style.md`, `planning.md`,
  the package guides, the plan-feature skill's Do bullet, plan-critic's check.

## Non-functional requirements

- ≥ 90 % line coverage on every new or changed lib file (per chain).
- The `agentctl deps` validation stays as a second line of defence after `pub add`.

## Out of scope

- Changing an existing constraint (`dependency_upgrades`).
- Retiring format 2 and moving the agentctl test fixtures to format 3.
- Amending `import_data`'s plan (format 2: it keeps running; its agents just can't bump).
- `dependency_overrides`, path, git and hosted sources, SDK packages.

## Wireframes

None.

## Open questions

None left; see the Decisions in `plan.md`.

## Decisions

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
