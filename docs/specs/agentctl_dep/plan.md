---
tags:
  - spec
topic: agentctl_dep
format: 3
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

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Flag | `self_hosting: true` added to requirements.md while planning; `publish-plan` commits it. (user) |
| D2 | Human steps | A new `agentctl step-deps <topic> <CC-SS>` (and `just step-deps`, 05-02) applies a human step's `deps:` and `version:` exactly as the deps phase does and makes the same `Agent-Phase: deps` commit; the human-chain procedure runs it first. (user) |
| D3 | Increments | A package's `To` is exactly the next patch, minor (patch 0) or major (minor and patch 0) of its `From`; a version with a build number raises it by exactly one; one without may not gain one. (user) |
| D4 | Baseline | Measured from each pubspec at `git merge-base HEAD origin/dev`, `HEAD` when that fails. A `dev` that moved past a planned version fails plan-check until the row is re-planned. (user) |
| D5 | Rollout | The new rules apply to `format: 3` plans only. Format 2 validates as today (its agents can no longer edit pubspecs, so they bump nothing; the ground rules tell them to skip a **Do** bullet that bumps or edits a pubspec). A format-2 step with `version:` or `deps:` is rejected. *(user; the rejection and the skip: planner)* |
| D6 | Grammar | `add:` entries are pub-add descriptors `[dev:]name[:constraint]`; a pub.dev name needs a real constraint (not `any`); a workspace package is the bare name; `{` sources, `override:`, invalid names and Flutter SDK packages are rejected; `remove:` takes bare names; `deps:` has no other keys. A name missing from pub.dev halts the deps phase. (user: no objection) |
| D7 | Constraint changes | Adding a package that is already a dependency, or removing one that isn't, is rejected, judged from the baseline plus every earlier step's `deps:` in plan order. (user: no objection) |
| D8 | pub add | One `pub add` call per package with every descriptor (`dev:` passed through) instead of a separate `--dev` call; a bare workspace name is passed as `name:any`; removals run before adds. (user: no objection) |
| D9 | fuzz_support | A `characterize` step must add `dev:fuzz_support` only in a Flutter package without it; `tool/agentctl` and `fuzz_support` itself are exempt. (user: no objection) |
| D10 | Multi-package | On a step naming several packages (human only), `version:` and `deps:` are maps keyed by package. (user: no objection) |
| D11 | Failure | A failing pub call puts the pubspecs and `pubspec.lock` back as they were and halts at `<id> deps` with pub's last 15 lines; an outage-looking output is retried by `InfraRetry` first; the halt is not overridable. (user: no objection) |
| D12 | check | `check` halts (no fixer, no override) on a `pubspec.yaml` or `pubspec_overrides.yaml` in the agents' diff; deps and human commits are left out; `pubspec.lock` is not judged, since the orchestrator's own `pub get` rewrites it and the pre-edit hook denies it to agents. (user: no objection) |
| D13 | Disputes | No new arbitration path: an undeclared dependency is a `test_dispute`; the arbiter prompt rules it `spec_wrong` when the planned behaviour needs it. (user: no objection) |
| D14 | Hooks | `pre_bash.sh` also denies `pub remove`; both hooks share the message of the pubspec guard note. (user: no objection) |
| D15 | Package guides | 05-03 rewrites the "Bump `version:`" lines of the package guides by hand; a guide-only edit bumps no package version, so the human steps name only `tool/agentctl`. *(planner)* |
| D16 | Lesson | 05-03 deletes the 2026-10-15 version-bump entry of `docs/lessons/planner.md`: plan-check now enforces it. (user: no objection) |
| D17 | This plan | Format 3 with `version:` on each chain's first step and a Versions table, plus a Do bullet that bumps `tool/agentctl` by hand, because the trusted root still runs today's hooks and prompts. No step declares `deps:`. Chain 05's bump (05-01) is there to exercise `step-deps` on a real step (A18). *(planner)* |
| D18 | Versions | One minor per chain for `tool/agentctl`, as the Versions table lists. *(planner)* |
| D19 | Deps phase | `DepsPhase`, order 5, `appliesTo` = `declaresDeps`, done on a `deps` commit; commit subject `build(<scope>): <id> deps and version`; scope the step's packages' `pubspec.yaml` and `pubspec.lock`; `Dependencies.resolve` runs before the commit. *(planner)* |
| D20 | Applier | `DepsApplier` is a plain class in `chain/presentation/run/`, built by the phase and `stepDeps`, restoring from a `ws.files` snapshot rather than git. *(planner)* |
| D21 | Layout | Entities, rules, the merge-base reader `package_baselines` and `planIssuesAtBase` (in `plan_rules.dart`) in `plan/domain/` (`dep_entry`, `package_deps`, `package_baseline`, `deps_rules`, `version_steps`, `version_rules`, `versions_table`, `dep_state_rules`, `format3_rules`), because `chain` and `feature` may import only `plan/domain`; the applier, phase, `stepDeps` and command in `chain/presentation/`. *(planner, plan-critic)* |
| D22 | Messages | Issue texts are exactly those of the notes; tests assert them with `contains`. *(planner)* |
| D23 | New packages | A package without a pubspec at the baseline needs only a well-formed first version, and the state rules start it with no dependencies and no Flutter. Agents can no longer write a pubspec, so a new package is scaffolded in a human step; `DepsApplier` refuses a package with no directory. *(planner, plan-critic)* |
| D24 | Pre-release | Versions are digits only (`major.minor.patch`, `+build` for the app); pre-release versions are rejected. *(planner)* |
| D25 | Workspace names | Workspace packages are the directory names of the root pubspec's `workspace:` entries; a workspace without a root pubspec has none. *(planner)* |
| D26 | Table | plan.md's `## Versions` section, rows `\| Package \| From \| To \| Step \|`, backticks allowed in cells. *(planner)* |
| D27 | Hook timeout | `post_edit.sh` keeps its 300 s timeout in `agent_settings.dart`; only the comment there about resolving dependencies changes. *(planner)* |
| D28 | Phase lists | `pr_body.dart`, `github_reporter.dart` and `gate_override.dart` keep their phase lists; `deps` is unoverridable because `_allowed` already excludes it. *(planner)* |
| D29 | Property tests | None: `fuzz_support` depends on Flutter. *(planner)* |
| D30 | Out of scope | Changing a constraint (`dependency_upgrades`), retiring format 2, moving test fixtures to format 3, amending `import_data`'s plan, overrides and non-pub.dev sources. (user) |
| D31 | Codegen | A step adding a freezed class or an injectable annotation commits the generated part and `injection.config.dart`, made with `dart run tool/agentctl/bin/gen.dart tool/agentctl` from the repo root. *(planner)* |
| D32 | step-deps scope | `step-deps` refuses agent steps, commits locally and never pushes; the logic is `stepDeps()`, the command a thin `GateCommand`. *(planner)* |
| D33 | Verify | `dart analyze --fatal-infos lib` (never the frozen tests), `test/structure_test.dart` and the step's test files. *(planner)* |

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
