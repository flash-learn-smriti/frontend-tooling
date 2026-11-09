---
tags:
  - spec
topic: agentctl_dep
format: 4
---
# Agentctl dep — plan

Requirement: [[specs/agentctl_dep/requirements|requirements]]. Workflow: [[planning]].
Milestone: [[orchestrator_v5]] (its feature `declared_dependencies`). Builds on
[[specs/agentctl_commands/plan|agentctl_commands]] (`GateCommand`, `RepoFor` in the container,
the phase registration).

Chains 01–04 are agent chains on `tool/agentctl` under `self_hosting: true`; chain 05 is a
[[specs/agentctl_dep/notes/human_chain|human chain]] for `docs/`, `.claude/`, the `justfile` and
the guides. Every agent run executes the trusted root, so this feature's own chains still use
today's hooks and prompts: each chain's first step carries both `version:` and a Do bullet that
bumps the version by hand (D17).

- Declarations: [[specs/agentctl_dep/notes/deps_declaration|deps declaration]],
  [[specs/agentctl_dep/notes/dep_entry|DepEntry]],
  [[specs/agentctl_dep/notes/package_deps|PackageDeps]].
- Versions: [[specs/agentctl_dep/notes/version_rules|version rules]],
  [[specs/agentctl_dep/notes/versions_table|Versions table]],
  [[specs/agentctl_dep/notes/package_baseline|PackageBaseline]],
  [[specs/agentctl_dep/notes/format_3|format 3]].
- The run: [[specs/agentctl_dep/notes/deps_phase|deps phase]],
  [[specs/agentctl_dep/notes/deps_applier|DepsApplier]],
  [[specs/agentctl_dep/notes/pubspec_guard|pubspec guard]],
  [[specs/agentctl_dep/notes/step_deps|step-deps]].

## Decisions

- [[specs/agentctl_dep/notes/d1_flag|D1 — Flag]]
- [[specs/agentctl_dep/notes/d2_human_steps|D2 — Human steps]]
- [[specs/agentctl_dep/notes/d3_increments|D3 — Increments]]
- [[specs/agentctl_dep/notes/d4_baseline|D4 — Baseline]]
- [[specs/agentctl_dep/notes/d5_rollout|D5 — Rollout]]
- [[specs/agentctl_dep/notes/d6_grammar|D6 — Grammar]]
- [[specs/agentctl_dep/notes/d7_constraint_changes|D7 — Constraint changes]]
- [[specs/agentctl_dep/notes/d8_pub_add|D8 — pub add]]
- [[specs/agentctl_dep/notes/d9_fuzz_support|D9 — fuzz_support]]
- [[specs/agentctl_dep/notes/d10_multi_package|D10 — Multi-package]]
- [[specs/agentctl_dep/notes/d11_failure|D11 — Failure]]
- [[specs/agentctl_dep/notes/d12_check|D12 — check]]
- [[specs/agentctl_dep/notes/d13_disputes|D13 — Disputes]]
- [[specs/agentctl_dep/notes/d14_hooks|D14 — Hooks]]
- [[specs/agentctl_dep/notes/d15_package_guides|D15 — Package guides]]
- [[specs/agentctl_dep/notes/d16_lesson|D16 — Lesson]]
- [[specs/agentctl_dep/notes/d17_this_plan|D17 — This plan]]
- [[specs/agentctl_dep/notes/d18_versions|D18 — Versions]]
- [[specs/agentctl_dep/notes/d19_deps_phase|D19 — Deps phase]]
- [[specs/agentctl_dep/notes/d20_applier|D20 — Applier]]
- [[specs/agentctl_dep/notes/d21_layout|D21 — Layout]]
- [[specs/agentctl_dep/notes/d22_messages|D22 — Messages]]
- [[specs/agentctl_dep/notes/d23_new_packages|D23 — New packages]]
- [[specs/agentctl_dep/notes/d24_pre_release|D24 — Pre-release]]
- [[specs/agentctl_dep/notes/d25_workspace_names|D25 — Workspace names]]
- [[specs/agentctl_dep/notes/d26_table|D26 — Table]]
- [[specs/agentctl_dep/notes/d27_hook_timeout|D27 — Hook timeout]]
- [[specs/agentctl_dep/notes/d28_phase_lists|D28 — Phase lists]]
- [[specs/agentctl_dep/notes/d29_property_tests|D29 — Property tests]]
- [[specs/agentctl_dep/notes/d30_out_of_scope|D30 — Out of scope]]
- [[specs/agentctl_dep/notes/d31_codegen|D31 — Codegen]]
- [[specs/agentctl_dep/notes/d32_step_deps_scope|D32 — step-deps scope]]
- [[specs/agentctl_dep/notes/d33_verify|D33 — Verify]]

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| tool/agentctl | 0.75.0 | 0.76.0 | 01-01 |
| tool/agentctl | 0.76.0 | 0.77.0 | 02-01 |
| tool/agentctl | 0.77.0 | 0.78.0 | 03-01 |
| tool/agentctl | 0.78.0 | 0.79.0 | 04-01 |
| tool/agentctl | 0.79.0 | 0.80.0 | 05-01 |

## Facts found while planning

- **Hooks** are bash in `tool/agentctl/hooks/`, wired by `agentSettings()` in
  `lib/src/orchestrator/agent_settings.dart:149-268`. The pubspec branch is
  `hooks/post_edit.sh:14-27` (with `self_pubspec` under `AGENT_SELF_HOSTING`). The pub block is
  `hooks/pre_bash.sh:20-22` (`get|add|upgrade|downgrade`, untested). The test-writer's red pubspec
  allowlist is `hooks/pre_edit.sh:47`, and `pubspec.lock` is editable at `pre_edit.sh:32`.
- **Hook tests**: `test/edit_hook_test.dart` covers pre_edit and post_edit. Its
  "lets the test-writer write the pubspec at red under AGENT_SELF_HOSTING only" (:114),
  "resolves tool/agentctl/pubspec.yaml through deps under AGENT_SELF_HOSTING" (:204) and
  "ignores tool/agentctl/pubspec.yaml without AGENT_SELF_HOSTING" (:212) pin the old behaviour.
  `test/deps_test.dart` group `post_edit.sh` (:210) has four cases. `test/read_hooks_test.dart`
  group `pre_bash.sh` (:108) has no pub case.
- **`agentctl deps`**: `lib/src/commands/deps.dart`. `pubspecProblems` compares against `HEAD`,
  then `deps()` (:184-218) runs `flutter pub get` at the root, then `markResolved`. The run calls
  it through `Dependencies.resolve`/`pubGet` (`lib/src/chain/presentation/run/dependencies.dart`).
- **Phases**: `Phase` (`lib/src/chain/domain/phase.dart`) has `order`, `appliesTo`, `isDone` and
  `run`. Each implementation is `@LazySingleton(as: Phase, scope: 'run')` in
  `chain/presentation/phases/`, and `StepPipeline` sorts them by `order` (red is 10). The
  shortest is `snap_phase.dart`. `test/chain/presentation/phases/phase_registration_test.dart:68-92`
  asserts five phases with orders `[10,20,30,40,50]`.
- **Trailers**: `phases` (`lib/src/orchestrator/trailers.dart:29-47`), `RunAccess.has` and
  `nextUnit` (`lib/src/chain/presentation/run/run_access.dart:131-164`).
  `Committer.commitPhase` (`committer.dart`) runs codegen, commits (empty when nothing changed),
  and pushes. Preflight logs `  next: <unit>` (`preflight.dart:284-295`).
- **check**: `lib/src/gates/presentation/check_gate.dart`. `alwaysAllowed` (:18) passes
  `pubspec.lock`, and `_handWritten` makes a package pubspec exempt from `files:`.
  `StepContext.agentChanges` (`lib/src/step_context.dart:120-152`) skips `Phase: human` commits
  and protected paths. `CheckPhase._humanOnlyCheck` (`check_phase.dart:66`) lists the data keys
  that halt without a fixer.
- **plan-check**: `planIssues` (`lib/src/plan/domain/plan_rules.dart`) is called by `planCheck`
  (`plan/presentation/plan_check.dart`, sync today), `publishPlan`
  (`feature/presentation/publish_plan.dart:39`) and `Preflight.preflight`
  (`chain/presentation/run/preflight.dart:91`). Frontmatter keys are read leniently, and unknown
  keys are ignored. `Step` (`plan/domain/entities/step.dart`) is freezed over `fields`. `Plan` and
  `Chain` (`lib/src/spec.dart`) can be built in memory. Nothing reads a pubspec version today.
- **Test doubles**: `RecordingShell` (`test/support/recording_shell.dart`) records calls, answers
  with `on`/`onEach`, and has `passThrough` for git. `Fixture.create()` (`test/_fixture.dart`)
  writes `packages/demo` (Flutter, `0.1.0`) and `apps/smriti` (`1.2.3+4`) and has no root
  pubspec and no origin. `chainFixture()` adds an origin with `feat-topic`, and
  `chainRunScope`/`chainRun` take `ws:` and `resolveDependencies:`.
- **Disputes**: only the implementer's `test_dispute` goes to the arbiter
  (`ladder_attempt.dart:58`). A test-writer or fixer dispute is fed back to the gate, and two in a
  row halt.
- **Prompts**: `implementer.md:19-22`, `test-writer.md:41-45` and `quality-reviewer.md:13` carry
  the version-bump text. The red brief carries it at `red_phase.dart:72-74` and `:80-82`, and the
  ground rules at `brief_fragments.dart:10-12`. `test/chain/presentation/phases/red_phase_test.dart:78,81`
  assert `contains('pubspec.yaml')`, which still holds with the new ground rules.
- **Failure** (`lib/src/core/failure.dart`): `Failure.parse(source, reason)` and
  `Failure.gate(text, isTransient:)`. `transientText` is in `lib/src/orchestrator/retry.dart:43`.
- **Guides that tell agents to bump**: root `AGENTS.md:91` (`CLAUDE.md` is a symlink),
  `tool/agentctl/AGENTS.md:73`, `apps/smriti/AGENTS.md:91`, and the "Bump `version:`" lines of
  `analytics`, `core:62`, `design:93`, `feature_backup:55`, `feature_card:83`,
  `feature_home:68`, `feature_profile:53`, `feature_search:67`, `feature_settings:77`,
  `feature_stats:72`, `feature_study:63`, `feature_welcome:49`, `fuzz_support:40` and
  `test_support:45`. Also `docs/guides/code_style.md:86-89`, `dependency_injection.md:66`,
  `testing.md:22-23,238`, `planning.md:147,272-274,284`,
  `docs/workflow/workflow_enforcement.md:65,87`, `workflow_chain_run.md:126`,
  `workflow_roles_and_models.md:23`, `.claude/skills/plan-feature/SKILL.md:152-153` and
  `.claude/agents/plan-critic.md:31`.
- **In flight**: `import_data` (format 2, chain 13) keeps running under D5.

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-declarations/` | Parse `deps:`, `version:` and pubspecs: the entities and the shape rule | tool/agentctl |
| 02 | `chains/02-plan_check_rules/` | Version, table and state rules; format 3 in `planIssues`; merge-base baselines in every caller | tool/agentctl |
| 03 | `chains/03-deps_phase/` | `DepsApplier`, the deps phase, `nextUnit`, `check`'s pubspec halt, `step-deps` | tool/agentctl |
| 04 | `chains/04-agent_guards/` | Hooks deny pubspecs and pub; briefs and prompts lose the bump | tool/agentctl |
| 05 | `chains/05-human_docs/` | Guides, skill, plan-critic, `just step-deps`, package guides (human) | tool/agentctl |

- 01-01 `DepEntry` · 01-02 `PackageDeps` and the `Step` getters · 01-03 shape rule ·
  01-04 version steps · 01-05 `PackageBaseline`
- 02-01 step version rules · 02-02 Versions table · 02-03 dependency state rules ·
  02-04 merge-base reader · 02-05 format 3 in `planIssues` · 02-06 `planCheck` ·
  02-07 preflight · 02-08 publish-plan
- 03-01 `DepsApplier` · 03-02 `DepsPhase` · 03-03 `nextUnit` · 03-04 `check` reports
  pubspec edits · 03-05 check phase halts · 03-06 `step-deps`
- 04-01 `pre_edit.sh` · 04-02 `post_edit.sh` · 04-03 `pre_bash.sh` · 04-04 briefs ·
  04-05 prompts · 04-06 arbiter
- 05-01 guides and workflow docs · 05-02 skill, plan-critic, justfile · 05-03 root and package
  guides, lesson
