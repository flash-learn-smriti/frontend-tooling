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

- [[specs/agentctl_dep/notes/a1_given_a_flutter_package_step_with|A1 — Given a Flutter package step with]]
- [[specs/agentctl_dep/notes/a2_given_a_tool_agentctl_step_adding|A2 — Given a tool/agentctl step adding pub_semver:2.2.0]]
- [[specs/agentctl_dep/notes/a3_given_a_step_with_version_0|A3 — Given a step with version: 0.2.0]]
- [[specs/agentctl_dep/notes/a4_given_a_step_with_neither_deps|A4 — Given a step with neither deps]]
- [[specs/agentctl_dep/notes/a5_given_a_deps_commit_for_01|A5 — Given a deps commit for 01-01]]
- [[specs/agentctl_dep/notes/a6_given_pub_add_fails|A6 — Given pub add fails]]
- [[specs/agentctl_dep/notes/a7_given_any_writer_role|A7 — Given any writer role]]
- [[specs/agentctl_dep/notes/a8_given_any_role|A8 — Given any role]]
- [[specs/agentctl_dep/notes/a9_given_an_agents_commit_of_step|A9 — Given an agents' commit of step]]
- [[specs/agentctl_dep/notes/a10_given_a_format_3_plan|A10 — Given a format-3 plan]]
- [[specs/agentctl_dep/notes/a11_given_a_format_3_plan|A11 — Given a format-3 plan]]
- [[specs/agentctl_dep/notes/a12_given_a_characterize_step_in_a|A12 — Given a characterize step in a]]
- [[specs/agentctl_dep/notes/a13_given_chain_01_on_demo|A13 — Given chain 01 on demo]]
- [[specs/agentctl_dep/notes/a14_given_the_app_at_0_5|A14 — Given the app at 0.5.9+0]]
- [[specs/agentctl_dep/notes/a15_given_plan_md_s_versions_table|A15 — Given plan.md's Versions table with a]]
- [[specs/agentctl_dep/notes/a16_given_chain_01_s_deps_commit|A16 — Given chain 01's deps commit already]]
- [[specs/agentctl_dep/notes/a17_given_a_human_step_naming_design|A17 — Given a human step naming design]]
- [[specs/agentctl_dep/notes/a18_given_human_step_05_01_declares|A18 — Given human step 05-01 declares version]]
- [[specs/agentctl_dep/notes/a19_given_a_test_writer|A19 — Given a test-writer]]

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

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
