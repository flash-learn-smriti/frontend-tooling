---
tags:
  - spec
topic: edit_agentctl
format: 2
---
# Edit agentctl — plan

Requirement: [[specs/edit_agentctl/requirements|requirements]]. Workflow: [[planning]]. Milestone:
[[orchestrator_v5]] (this is its feature `agentctl_self_hosting`).

Adds [[specs/edit_agentctl/notes/self_hosting|self hosting]], the
[[specs/edit_agentctl/notes/trusted_root|trusted root]], the
[[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]] and
[[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

> [!important] Chain 01 is a [[specs/edit_agentctl/notes/human_chain|human chain]]
> It changes `tool/`, `docs/`, `.claude/` and `justfile`, which no chain can write yet. Run it in
> an interactive session, step by step, tests first. Nothing self-hosted runs until it is merged
> into `dev`: the trusted root of the next feature is the merge-base that contains it.

## Decisions

| # | Topic | Decision |
| --- | --- | --- |
| D1 | Execution | One human chain (`runner: human` on every step), done interactively; steps sized like agent steps (≤ 3 lib files, ≤ 6 cases) though plan-check does not enforce size on human steps. |
| D2 | Flag | `self_hosting: true` in the committed requirements.md frontmatter; absent or `false` is off. `just feature-start TOPIC= ISSUE= SELF_HOSTING=1` (`feature-start --self-hosting`) writes it; the template gets no key (A3). |
| D3 | Trust scope | Under the flag everything a run executes or reads from `tool/agentctl` comes from the merge-base of `HEAD` with `origin/dev`: the orchestrator process, the gate binary, `run.sh`, the hooks, prompts, templates and `config.yaml` (A4–A7). |
| D4 | Without the flag | Today's sources stay: `HEAD` for the snapshot, the working tree for compile, prompts, templates and config. A feature's human-chain changes to agentctl keep reaching its own agent chains (A28). |
| D5 | Launcher | `tool/agentctl_trusted.sh <topic> <args…>` (protected, outside `tool/agentctl`; `<topic>` is consumed, the rest passed on). Reads the flag from `git show HEAD:docs/specs/<topic>/requirements.md` with exactly `frontmatterFlag`'s rule; off → `exec dart run tool/agentctl/bin/agentctl.dart "$@"`. On: `git fetch origin dev` (failure → exit 3), merge-base, `git worktree prune`, a detached worktree at `<state>/agentctl/<topic>/trusted` (`checkout --force --detach` + `git clean -fd` to move it), `flutter pub get --enforce-lockfile`, `dart compile exe` into `<state>/agentctl/<topic>/trusted-bin/agentctl` unless its `.sha` matches, exec with `AGENT_TRUSTED_ROOT`. `feature-finish` removes the root with `git worktree remove --force` (A7). *(planner: name, layout, hardening)* |
| D6 | Restart | Under the flag the exit-75 restart compares the merge-base's `tool/agentctl` tree before and after preflight, not `HEAD`'s (A9). *(planner)* |
| D7 | Recipes | Every `justfile` recipe that takes `TOPIC` (chain, feature-run, restack, gh-sync, publish-plan, progress, status, rollback, …) calls agentctl through the launcher, re-runs on 75 and 3 included. `just plan-check` and `just agentctl-test` keep running the worktree's code on purpose. |
| D8 | Write paths | Under the flag, for `tool/agentctl` only: agent settings `denyWrite` and Edit/Write denies list every `tool/` entry but `agentctl`; `pre_edit.sh` allows it; `run.sh` binds it read-write; `Repo.protectedChanges` and the startup check exclude it; `StepContext.agentChanges` keeps it (tracked and untracked); `inAnyPackage` includes it (A8, A10–A13). Hooks and `run.sh` in the worktree become data: they execute from the snapshot. *(planner)* |
| D9 | `files:` in agentctl | A `tool/agentctl` step's `files:` may name any hand-written non-test file under it (lib, bin, prompts, templates, hooks, sandbox, `config.yaml`, `build.yaml`); check fails an unlisted one. Generated files and `pubspec.yaml` need no listing (A14). *(planner)* |
| D10 | plan-check | An agent step on `tool/agentctl` needs the flag (A1, A2). Its `verify:` must name test files: `dart test` without a `_test.dart` argument and `just agentctl-test` are whole-suite commands and rejected (A22). |
| D11 | Codegen | Under the flag, when `tool/agentctl/pubspec.yaml` lists `build_runner` and this phase's pending changes touch `tool/agentctl`, the orchestrator runs `dart run build_runner build -d` there through the tooling snapshot's `run.sh` (gate sandbox, offline; `agentctl deps` already resolved outside) before the phase commit (A16, A17). A non-zero exit is logged and the next gate judges the tree *(planner)*. Changed after the plan-critic showed unsandboxed codegen runs agent-controlled code (package config, cached build script, build hooks). |
| D12 | Test runner | `flutter_tests.dart` picks `dart test` for a package whose pubspec has no `sdk: flutter` dependency, `flutter test` otherwise; same JSON reporter and `--timeout` (A18). *(planner: by SDK, not by path)* |
| D13 | Per-step tests | For a `dart test` package, polish `--verify`, check's fallback and the quick gate run the named plus touched test files (A19, A20); Flutter packages unchanged. `dart test` has no `--no-pub`: a resolution failure inside the sandbox is an infra failure. |
| D14 | Chain gate | When the chain changed `tool/agentctl`: `dart analyze --fatal-infos` and the full `dart test` there once (about 9 min; within the workspace gate's budget). Under the flag a failure gets the per-package fixer; without it (a human's change) the failure halts. Diff coverage stays `packages/` and `apps/` (A21). |
| D15 | Boundaries | Polish skips `check_import_boundaries.sh` for a directory outside `packages/` and `apps/` until `agentctl_foundation` extends the script. *(planner)* |
| D16 | Refactor scope | `tdd: refactor` is allowed in any package, flag or not (the app will use it). |
| D17 | Refactor plan rules | No `tests:`, `stubs:`, `goldens:` or `passes_at_red:`; 1–3 `files:`; the usual size rules (A23). |
| D18 | Refactor run | No red. The implementer may edit, move and split tests: the run sets `AGENT_TDD` for every launch and `pre_edit.sh` lets the implementer edit tests when it is `refactor`; the green gate skips its test-edit check; check skips the red-snapshot drift (A24). *(planner: env var)* |
| D19 | Case identity | The multiset of non-`group` declaration names over the package's test files at `StepContext.base()`, file and group ignored. A name whose count drops is lost → `lost_cases`; a drop in the package's total `assertionCount` → `weakened_tests`; both human-only → halt (A25, A26, A29). *(planner: multiset, groups ignored, assertion total)* |
| D20 | Refactor tests run | Modified test files plus test files importing a modified or deleted lib file, following `export` directives inside `lib/` (A27). *(planner: export-following)* |
| D21 | Failing case | A selected case that fails is `failing_cases`: check fails and the fixer runs; only a lost name halts (A27). *(planner)* |
| D22 | Coverage | The ≥ 90 % rule does not apply to this human chain; every new branch has a named case. |
| D23 | Property tests | None: agentctl has no `fuzz_support` / `kiri_check`; pure functions get example cases. *(planner)* |
| D24 | Docs | Minimal: `planning.md` (tdd modes, a Self hosting section, the agentctl `verify:` form), `workflow_enforcement.md` (trust rule), the `/plan-feature` skill and the `plan-critic` agent. |
| D25 | Version | `tool/agentctl` 0.27.0 → 0.28.0 in 01-01, once for the chain. *(planner)* |
| D26 | Sandbox proof | 01-10 runs the full agentctl suite inside the gate sandbox with the flag and fixes the test environment it needs (git identity, `HOME`), recording the result in `docs/workflow/workflow_sandbox_findings.md`. *(planner)* |
| D27 | Analyzer config | `tool/agentctl/analysis_options.yaml` stays protected under the flag: `pre_edit.sh` checks it before the agentctl arm, `protectedChanges` filters `tool/agentctl/**` in Dart except it, `run.sh` ro-binds it inside the read-write `tool/agentctl` (A8). *(planner, plan-critic)* |
| D28 | Briefs | Under the flag a `read:` entry under `tool/agentctl` is no longer protected, so it is not inlined and the agent reads it itself (A30). *(planner, plan-critic)* |
| D29 | Flag at run time | Every run reads the flag from `HEAD`'s requirements.md (`selfHostingAtHead`), as the launcher does. `AGENT_TRUSTED_ROOT` set and the flag on must agree, else `GateError`; a root at an older merge-base exits 75 so the launcher moves it (A7). *(planner, plan-critic)* |
| D30 | Forbid in agentctl | Under the flag `forbid:` and `forbid_global` apply to every added non-test line under `tool/agentctl`, not only `lib/`; the check gate reads `forbid_global` from the trusted `config.yaml` that `snapshotTooling` copies into the read-only bin dir; missing → the gate fails (A31). *(planner, plan-critic)* |
| D31 | Commit template | Phase commit messages come from the trusted root's `templates/commit.md`, so an agent cannot forge `Agent-Phase: human` (A32). *(plan-critic)* |
| D32 | Human-chain fixes | A seam found by a later step (01-28) is fixed in a separate `fix(agentctl)` commit carrying the owning step's `Agent-Step`. *(planner)* |

## Facts found while planning

Entities and rules have notes: [[specs/edit_agentctl/notes/self_hosting|self hosting]],
[[specs/edit_agentctl/notes/trusted_root|trusted root]],
[[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]],
[[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]], [[specs/edit_agentctl/notes/chain_run|ChainRun]]. Everything else, all under
`tool/agentctl/` unless noted:

### Trust and startup

- `_runChain` (`lib/src/orchestrator/entry.dart:288`) order: `protectedChanges` startup check (:301) → `paths.ensure()` → `snapshotTooling` (:310) → tool and SDK checks, `requireGateSandbox` → `compileAgentctl` (:315) → `writeSettings` (:316) → config loads (:329-333). The `common` env (:318-327) carries `AGENT_BIN`, `AGENT_BIN_DIR`, `AGENT_CACHE_DIR`, `AGENT_TOOLING`.
- `snapshotTooling` (`entry.dart:155-174`) writes `git show HEAD:` of `sandbox/run.sh` and `trustedHooks` (:144-150: `session_start`, `pre_bash`, `pre_edit`, `pre_read`, `post_edit`) into `StatePaths.toolingDir` (`paths.dart:64`), mode 0755. `probeContext` (`commands/probe_context.dart:128`) calls it too.
- `compileAgentctl` (`entry.dart:177-208`) hashes the working tree's `lib/**.dart` + `bin/agentctl.dart` (FNV-1a stamp in `<bin>.stamp`), `dart compile exe` into `<state>/bin/agentctl` (`paths.dart:54,60`).
- State dir: `StatePaths.forTopic` = `${XDG_STATE_HOME:-~/.local/state}/agentctl/<topic>` (`paths.dart:16-21`).
- Restart: `restartCode = 75` (`run_chain.dart:430`); `_agentctlCode()` (:840-846) = `git ls-tree HEAD tool/agentctl/lib tool/agentctl/bin tool/agentctl/pubspec.yaml`, taken at :599 and compared at :683-687. `justfile` `chain` (:368) re-runs once on 75 or 3; `feature-run` (:400) loops ≤ 10 times on 75. `AGENTCTL := "dart run tool/agentctl/bin/agentctl.dart"` (`justfile:27`).
- No merge-base with `dev` exists today; `chainBase()` (`run_chain.dart:388`) is merge-base with `baseRef` (`origin/feat-<t>` or the lower chain). `dev` is a literal (`feature.dart:91` creates worktrees from `origin/dev`).
- Other worktree reads of agentctl files on a run path (plan-critic): `repo.dart:301` (`templates/commit.md`, the phase commit message), `run_chain.dart:560` (`planIssues` → `Budgets.load`), `briefs.dart:321`, `agentctl.dart:130` (infra retry budget), `agentctl.dart:185` (feature-run board config). `run.sh` hides `/home` and `$HOME` behind tmpfs and re-adds only `AGENT_BIN_DIR` (ro) and `AGENT_CACHE_DIR`, so a gate cannot see the tooling dir. `_runChain` has no `Plan` before the protected check, settings or `common`: the plan loads in `ChainRun.preflight`. `const CommitScope(allowed: inAnyPackage)` at all four callers. `feature-finish` deletes the state dir (`feature.dart:736`).
- Prompts: `roles.dart:59,63`, read per launch at `run_chain.dart:3016-3018`. Templates: `templates.dart:11` (`ws.read('tool/agentctl/templates/$name.md')`). Config: `config.dart:9` `_configPath`, loaders `AgentctlConfig.load` (:56), `Budgets.load` (:187), `LadderConfig.load` (:258); also a gate-cache input (`gate_cache.dart:21`).

### Protected paths and write paths

- `protectedPaths` (`lib/src/protected_paths.dart:5-16`): `tool .claude .github docs justfile CLAUDE.md AGENTS.md melos.yaml analysis_options.yaml pubspec.yaml`; `isProtectedPath` is a prefix match.
- `Repo.protectedChanges` (`orchestrator/repo.dart:184-206`): `git status --porcelain=v1 -z -uall -- <protectedPaths>` plus `.git` when the git dir moved. Callers: startup `GateError` (`entry.dart:301`), `_requireProtected` (`run_chain.dart:3368`) after every agent launch (:3227) and gate (:3568) → `Halt('a protected path was modified')`.
- Agent settings (`orchestrator/agent_settings.dart:125-241`): `protectedAbs` (:132-134) into `denyWrite` (:154) and `Edit`/`Write` denies (:181-186); hooks point at `<tooling>/<name>.sh` (:135); post-edit hook registered for writer roles (:226-236).
- `sandbox/run.sh:34-38`: `protected=(… .git)` each `--ro-bind`; then read-write holes `tool/agentctl/.dart_tool` and `tool/agentctl/build`; env passthrough list (:66-80). Gates run as `bash <runSh> <bin> <gate> …` (`gate_runner.dart:105-144`).
- `hooks/pre_edit.sh:20-29`: `tool/*` denied; only `packages/*|apps/*|pubspec.lock` editable; `AGENT_PACKAGES` restriction (:31-35); roles: test-writer at red may write `*/test/*`, `*/lib/*`, package pubspec and `dart_test.yaml`; implementer never a test (`*/test/*|*_test.dart`). No test covers `pre_edit.sh` today.
- `hooks/post_edit.sh:14-24`: only `packages/*/pubspec.yaml|apps/*/pubspec.yaml` (and overrides) call `"$AGENT_BIN" deps`; analyze branch (:29-33) only `packages/*/*|apps/*/*`.
- `pubspecProblems` (`commands/deps.dart:28-104`) walks `.`, `packages/*`, `apps/*` only; `path:` targets must be inside `packages/` or `apps/` (:33-35). `dependenciesStale` (:223-242) already covers workspace members.
- `StepContext.agentChanges` (`lib/src/step_context.dart:91-115`): drops `isProtectedPath` and `isGateIgnored` paths; untracked files only under `packages/` or `apps/` (:106-108).
- `run_chain.dart`: `dirsOf` / `inStep` (:877-892) already allow the step's dirs; `inAnyPackage` (:888-892) is `pubspec.lock`, `packages/`, `apps/` — used by fixer scopes at :1341, :1528, :2016, :2037.

### Gates

- Every test run is `flutter test --no-pub --reporter json` (`flutter_tests.dart:251-273`, `runFlutterTests` :236, `runPackageTests` :245, env `gateTestEnv = {'CI': 'false'}`); no `dart test` anywhere in `lib/`. `tool/agentctl/pubspec.yaml` depends on `test`, not `flutter_test`.
- Red (`commands/red.dart`): `none` → ok early (:15-17); runs `runFlutterTests` per package (:31-32); lib changes from `git.uncommitted()` (:70-76).
- Green (`commands/green.dart:259-282`): `none` → only uncommitted non-delete test edits fail; else tests frozen since the red commit; `verify:` via `ws.bash` at the worktree root (:313-320).
- Polish (`commands/polish.dart:436-450`): format, `dart fix --apply`, format, `_lint` = `dart analyze --format=machine .` (:397-411) + `bash tool/check_import_boundaries.sh <dirs>` (:413-423). `polishVerify` (:456-520) runs the whole package via `runFlutterTests(ctx.ws, dir, const [])` (:484-494); `directDependents` (:524-548) scans only `packages/`, `apps/`. Snapshot file `.agent/runs/<topic>/<step>-polish-snapshot.json` (:425-430).
- Check (`commands/orchestrator_gates.dart:67-175`): `_missingCases` (:197-232, falls back to `runFlutterTests`), scope on `agentChanges()`, `files:` via `_handWrittenLib`, forbid, golden images, red-snapshot drift (`snapshotAt` :32-58 at the red commit; skipped when `tdd == 'none'`, :150). Result keys: `missing_cases`, `outside_packages`, `outside_files`, `forbidden`, `undeclared_images`, `test_drift`.
- `phaseCheck` (`run_chain.dart:1239`): `_humanOnlyCheck = ['outside_packages', 'undeclared_images']` (:1237) halts; anything else climbs the fixer ladder with a brief listing each key.
- Quick gate (`orchestrator_gates.dart:464-501`): `.where((d) => d != 'tool/agentctl')`; `_analyzeAndTest` (:400-425).
- Chain gate (`workspaceGate`, :252-373): `testPackages` (:234-242) keeps only `packages/`, `apps/`; then `just lint` (melos: `packages/**`, `apps/**`), `dart format --output=none --set-exit-if-changed .` (whole repo), `docsCheck`, diff coverage (`diff_coverage.dart:7-10,97-115`, `packages`/`apps` only).
- `testDeclarations` (`dart_source.dart:20-58`) returns `'<callee>: <name>'` for `group|test|testWidgets|fuzzProperty|property|blocTest`; interpolation stays literal.
- `tdd` branches: `run_chain.dart:394-397` (`nextUnit`) and :908-914 (`runStep`) skip red for `none`, green for `characterize`; `phaseGreen` brief :1028; spec review skips characterize :1568; `briefs.dart:310,320,328,368`; `plan_check.dart:73,87,192,236,240,303`.

### plan-check, feature-start

- `planIssues` (`commands/plan_check.dart:39-41`) runs `sizeIssues` only for agent steps; `stepIssues` (:175-323) for all. `packages:` resolve through `Workspace.packageDir` (`workspace.dart:39-44`), which already accepts `tool/agentctl` — and so does plan-check for agent steps today (the gap A2 closes). `files:` must sit under `<pkg>/lib/` (:93-99). `_runsWholeTree` (:156-173, `_flutterTest` :348) only knows `flutter test`.
- Plan-check reads requirements.md only for existence (`spec.dart:176`) and the identifier rule (:396-434). `frontmatterNumber` (`estimates.dart:42-51`) reads numbers only; `setFrontmatterValue` (`commands/spec_docs.dart:150-162`) writes a key.
- `featureStart` (`orchestrator/feature.dart:45-203`): creates requirements.md through `new-spec` (:114-121) and `applyStartInfo` (`lifecycle.dart:88-142`), commits it, then `flutter pub get` + `just codegen` (melos, not agentctl) (:154-163) and commits `chore(<topic>): regenerate code` scoped to `packages/`, `apps/`, `pubspec.lock` (:170-184). CLI wiring `lib/agentctl.dart:249-264`; recipe `justfile:341`.
- `agentctl gen <pkg>` (`commands/agent_tools.dart:73-108`) runs build_runner when the pubspec has `build_runner:`; agents run it inside their sandbox.

### Suite

- 42 test files, no `dart_test.yaml`, no tags; the full suite took 548 s on the dev machine (2026-10-06). Tests import specific lib files (`package:agentctl/src/…`), not a barrel.
- Feature-start tests live in `test/lifecycle_test.dart`; chain runs in `test/run_chain_test.dart` (`chainFixture`); plan-check in `test/plan_format2_test.dart`; fixtures in `test/_fixture.dart`.

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-self_hosting/` | Human chain: flag, plan-check, write paths, trusted root and launcher, codegen, agentctl gate, `tdd: refactor`, docs | `tool/agentctl` |

- 01-01 — `self_hosting` on the plan and at `HEAD`
- 01-02 — `feature-start --self-hosting`
- 01-03 — plan-check: agentctl steps need the flag; whole-suite verify
- 01-04 — plan-check: agentctl `files:` and `tdd: refactor`
- 01-05 — protected paths under the flag
- 01-06 — briefs read agentctl files under the flag
- 01-07 — agent settings and the run env under the flag
- 01-08 — edit and post-edit hooks under the flag
- 01-09 — `pubspecProblems` covers agentctl
- 01-10 — gate sandbox binds agentctl; the suite inside it
- 01-11 — agent changes and commit scope include agentctl
- 01-12 — check: `files:` and `forbid:` beyond `lib/` in agentctl
- 01-13 — the trusted root
- 01-14 — snapshot and compile from the trusted root
- 01-15 — config from the trusted root
- 01-16 — prompts and templates from the trusted root
- 01-17 — check reads the trusted `forbid_global`
- 01-18 — restart on a merge-base change
- 01-19 — the launcher and the recipes
- 01-20 — agentctl codegen in the gate sandbox
- 01-21 — `dart test` for non-Flutter packages
- 01-22 — polish tests named and touched files
- 01-23 — quick gate covers agentctl
- 01-24 — chain gate covers agentctl
- 01-25 — refactor case names, assertions and test selection
- 01-26 — refactor verdict in check
- 01-27 — refactor phases, hook env and green gate
- 01-28 — a self-hosted step end to end
- 01-29 — planning docs, skill and critic
