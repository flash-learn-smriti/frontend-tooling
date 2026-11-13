---
tags:
  - spec
topic: edit_agentctl
format: 4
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

- [[specs/edit_agentctl/notes/d1_execution|D1 — Execution]]
- [[specs/edit_agentctl/notes/d2_flag|D2 — Flag]]
- [[specs/edit_agentctl/notes/d3_trust_scope|D3 — Trust scope]]
- [[specs/edit_agentctl/notes/d4_without_the_flag|D4 — Without the flag]]
- [[specs/edit_agentctl/notes/d5_launcher|D5 — Launcher]]
- [[specs/edit_agentctl/notes/d6_restart|D6 — Restart]]
- [[specs/edit_agentctl/notes/d7_recipes|D7 — Recipes]]
- [[specs/edit_agentctl/notes/d8_write_paths|D8 — Write paths]]
- [[specs/edit_agentctl/notes/d9_files_in_agentctl|D9 — files: in agentctl]]
- [[specs/edit_agentctl/notes/d10_plan_check|D10 — plan-check]]
- [[specs/edit_agentctl/notes/d11_codegen|D11 — Codegen]]
- [[specs/edit_agentctl/notes/d12_test_runner|D12 — Test runner]]
- [[specs/edit_agentctl/notes/d13_per_step_tests|D13 — Per-step tests]]
- [[specs/edit_agentctl/notes/d14_chain_gate|D14 — Chain gate]]
- [[specs/edit_agentctl/notes/d15_boundaries|D15 — Boundaries]]
- [[specs/edit_agentctl/notes/d16_refactor_scope|D16 — Refactor scope]]
- [[specs/edit_agentctl/notes/d17_refactor_plan_rules|D17 — Refactor plan rules]]
- [[specs/edit_agentctl/notes/d18_refactor_run|D18 — Refactor run]]
- [[specs/edit_agentctl/notes/d19_case_identity|D19 — Case identity]]
- [[specs/edit_agentctl/notes/d20_refactor_tests_run|D20 — Refactor tests run]]
- [[specs/edit_agentctl/notes/d21_failing_case|D21 — Failing case]]
- [[specs/edit_agentctl/notes/d22_coverage|D22 — Coverage]]
- [[specs/edit_agentctl/notes/d23_property_tests|D23 — Property tests]]
- [[specs/edit_agentctl/notes/d24_docs|D24 — Docs]]
- [[specs/edit_agentctl/notes/d25_version|D25 — Version]]
- [[specs/edit_agentctl/notes/d26_sandbox_proof|D26 — Sandbox proof]]
- [[specs/edit_agentctl/notes/d27_analyzer_config|D27 — Analyzer config]]
- [[specs/edit_agentctl/notes/d28_briefs|D28 — Briefs]]
- [[specs/edit_agentctl/notes/d29_flag_at_run_time|D29 — Flag at run time]]
- [[specs/edit_agentctl/notes/d30_forbid_in_agentctl|D30 — Forbid in agentctl]]
- [[specs/edit_agentctl/notes/d31_commit_template|D31 — Commit template]]
- [[specs/edit_agentctl/notes/d32_human_chain_fixes|D32 — Human-chain fixes]]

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
