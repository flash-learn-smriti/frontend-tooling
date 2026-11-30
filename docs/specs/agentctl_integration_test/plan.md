---
tags:
  - spec
  - plan
topic: agentctl_integration_test
format: 4
---
# Plan — agentctl integration test

Requirement: [[specs/agentctl_integration_test/requirements|requirements]]. Workflow: [[planning]].
Chains 01 and 06 are each a [[specs/agentctl_integration_test/notes/human_chain|human chain]]; chains 02–05 are agent chains on `tool/agentctl` under
`self_hosting: true` ([[specs/agentctl_integration_test/notes/d1_self_hosting|D1]]). Unblocks chains 04–05 of `integration_harness`, whose
`agentctl_integration_contract` note this plan implements.

- Running: [[specs/agentctl_integration_test/notes/device_run|device run]], [[specs/agentctl_integration_test/notes/virtual_display|virtual display]], [[specs/agentctl_integration_test/notes/device_budgets|device budgets]].
- Guarding: [[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]].
- Proof: [[specs/agentctl_integration_test/notes/probe_findings|probe findings]] — **chain 01's probe must answer every row before chain 03 runs**; a "no"
  re-plans the steps that row names. The probe ran; D19–D22 are its re-plan.

Every agent run executes the trusted root (`dev`), so nothing these chains add takes effect in a run until merged;
their own tests use fakes only.

## Decisions

- [[specs/agentctl_integration_test/notes/d1_self_hosting|D1 — Self hosting is on]]
- [[specs/agentctl_integration_test/notes/d2_display_on_demand|D2 — The display starts in the gate process, on demand]]
- [[specs/agentctl_integration_test/notes/d3_four_cases|D3 — At most four cases per integration file]]
- [[specs/agentctl_integration_test/notes/d4_probe_and_smoke|D4 — A human probe first, a real smoke last]]
- [[specs/agentctl_integration_test/notes/d5_agent_t|D5 — agentctl t tries the display, then fails clearly]]
- [[specs/agentctl_integration_test/notes/d6_linux_packages|D6 — Integration files only in a package with a Linux runner]]
- [[specs/agentctl_integration_test/notes/d7_device_budgets|D7 — New device budgets]]
- [[specs/agentctl_integration_test/notes/d8_warm_state|D8 — Setup, doctor and preflight own the warm state]]
- [[specs/agentctl_integration_test/notes/d9_refactor_scan|D9 — integration_test is test code everywhere tests are guarded]]
- [[specs/agentctl_integration_test/notes/d10_value_options|D10 — -d and -x take a value in verify]]
- [[specs/agentctl_integration_test/notes/d11_green_twice|D11 — Green may build the app twice]]
- [[specs/agentctl_integration_test/notes/d12_runtime_dir|D12 — run.sh provides XDG_RUNTIME_DIR]]
- [[specs/agentctl_integration_test/notes/d13_device_env|D13 — Device run environment and Xvfb arguments]]
- [[specs/agentctl_integration_test/notes/d14_display_halts|D14 — A display that won't start in a gate halts]]
- [[specs/agentctl_integration_test/notes/d15_chains|D15 — Chain layout]]
- [[specs/agentctl_integration_test/notes/d16_versions|D16 — Versions]]
- [[specs/agentctl_integration_test/notes/d17_out_of_scope|D17 — Out of scope]]
- [[specs/agentctl_integration_test/notes/d18_name_matching|D18 — Cases are matched by name from the json reporter]]
- [[specs/agentctl_integration_test/notes/d19_case_timeout|D19 — Each device case carries its own timeout]]
- [[specs/agentctl_integration_test/notes/d20_xvfb_prep|D20 — XvfbDisplay prepares the socket dir and pins Mesa's EGL vendor]]
- [[specs/agentctl_integration_test/notes/d21_seed_exact_hash|D21 — The native-asset seed requires the locked sqlite3mc download]]
- [[specs/agentctl_integration_test/notes/d22_probe_replan|D22 — How the probe re-plan reshaped the chains]]

## Facts found while planning

Test harness notes: [[specs/agentctl_integration_test/notes/recording_shell|RecordingShell]]; errors: [[specs/agentctl_integration_test/notes/gate_error|GateError]].

- **plan-check.** `step_rules.dart` requires `tests[].file` to end `_test.dart` and sit under `$d/test/`
  ("is not under a listed package's test/"); `packageDir` maps `smriti` → `apps/smriti`. `step_size_rules.dart`:
  `maxCases = 6`, one test file per non-characterize step, `_valueOptions` = `-t --tags -n --name --plain-name -r
  --reporter`, so `-d linux` and `-x golden` read as non-`.dart` targets → "runs a whole package or folder".
  `stepIssues` is called directly by `test/plan/domain/note_id_rules_test.dart`.
- **Test runs.** `runFlutterTests(ws, dir, files)` (`gates/domain/flutter_tests.dart`, 321 lines; line cap 400) is a
  top-level function with nine callers (red, green, check, quick, polish, snap, refactor verdict, `t`, archive base). It
  runs `flutter test --no-pub --reporter json --timeout 60s <files>` (`dart test` without a Flutter dep) via
  `ws.runWithEnv(…, env: gateTestEnv)` (`{'CI': 'false'}`), no shell timeout. `TestRun(exitCode, tests, loadErrors,
  rawTail)`; `TestRun.parse` already skips lines not starting with `{`; no combine exists. `TestOutcome.matches` takes
  an exact name or a group-prefixed one. `Shell` has only `run`/`runWithEnv` (timeout kills, exit 124); there is no
  background-process API.
- **Gates.** Each gate is the gate binary under `sandbox/run.sh` (`SandboxedGates.run`, watchdog
  `budgets.gateTimeout(args.first)`; `step_gate_minutes: 40`, `workspace_gate_minutes: 45` in `config.yaml`). The
  gate binary builds its `Workspace` in `lib/agentctl.dart` and reads budgets only lazily through `ConfigRepository`;
  `StepContext` has no budgets. Green runs verify with `ctx.ws.bash(command)` (cwd root, no timeout). `characterize`
  skips green, so its `verify:` never runs. No-fixer halts are per call site: `CheckPhase._humanOnlyCheck` and red's
  `_characterizeHalt` via `haltIf`; green passes no `haltIf`.
- **Freeze and guards.** `Change.isTest` is `path.contains('/test/')`; `snapshotAt` lists `'$dir/test'` only, so every
  `.dart` under `test/` (helpers included, `test/harness/` too) is already frozen and covered by `forbid_tests`
  (`_addedIn(ctx, base, 'test')`). `integration_test/` is in none of them. Red's characterize `lib_changes` counts any
  non-test `.dart` change, so an `integration_test/harness/*.dart` helper fails characterize today.
  `pre_edit.sh`: `*/test/*|*_test.dart` is a test path; the test-writer in red may write `*/test/*|*/lib/*`, so an
  `integration_test/` helper is denied today.
- **Sandbox.** `run.sh`: `--unshare-net`, `--ro-bind / /`, `--dev /dev`, tmpfs `/tmp`, `/run`, `/home`; the worktree
  `--bind` read-write minus the protected list (so `apps/smriti/build` and `.dart_tool` are writable); `--clearenv`
  then `HOME`, `PATH`, `LANG`, `TERM`, `CI=true`, `PUB_CACHE`; no `XDG_RUNTIME_DIR` or `DISPLAY`. Tests read it as text
  (`orchestrator_units_test.dart` ~495). The Claude agent sandbox denies `/tmp/.X11-unix` and blocks Unix sockets
  ([[workflow_sandbox_findings]] findings 2, 24), so `agentctl t` (which runs there, not under `run.sh`) can't host Xvfb.
- **Warm state.** `tool/setup/system_packages.sh` already installs clang, cmake, ninja, pkg-config, GTK 3 and libsecret
  (pacman / apt / dnf); nothing installs Xvfb or Mesa or runs `flutter precache --linux`; `doctor.sh` checks none of
  them. The sqlite3 hook downloads into `.dart_tool/hooks_runner/shared/`, which `seedNativeAssets(ws, git)` copies
  from the main checkout at feature-start and in the deps phase only. Linux plugins: `flutter_secure_storage_linux`
  (libsecret, GTK; its googletest `FetchContent` is off) and `jni` (a JDK); neither downloads at build time.
- **Preflight.** `preflight()` (`chain/presentation/run/preflight.dart`) loads the plan and reaches `chain.steps`;
  `InfraFailure(what, lastError)` (`core/infra_failure.dart`) becomes exit 3 in `chain_run.dart`.
- **Tests and exemplars** (all ≤ 200 lines): `note_id_rules_test.dart` (168, plan rules), `budgets_test.dart` (109),
  `io_process_control_test.dart` (130), `solve_conflict_test.dart` (108, `RecordingShell`), `green_gate_test.dart` (91),
  `snap_phase_test.dart` (113, phase halts), `agent_tools_test.dart` (168), `step_context_test.dart` (123, mocked git), `run_sh_launcher_test.dart` (93), `gate_runner_test.dart` (168), `preflight_guards_test.dart` (139).
  `RecordingShell` (`test/support/recording_shell.dart`) records `calls`, `envs`, `cwds`, `timeouts`; replies via
  `onCall`. `red_gate_test.dart` (274), `edit_hook_test.dart` (307) and `check_gate_test.dart` (957) are too long to be
  exemplars. The real-git fixture is `Fixture.create` in `test/_fixture.dart` (seeds `packages/demo`);
  `test/support/flutter_shell.dart` answers with suite `test/answer_01_01_test.dart`; `FakeGates`/`CheckGates`
  (`test/support/chain_run_harness.dart`) implement `Gates`; `PreflightUnit` seeds `packages/demo`.
- **Size rules** live in `sizeIssues(ws, plan, step, budgets)` (`step_size_rules.dart`), which `stepIssues` never calls;
  `planStep` hard-codes `test/<id>_test.dart`. `ws.files.exists` takes an absolute path, `ws.exists` a root-relative one.
- **Parse.** `TestOutcome.passed` is `result == 'success'` (`flutter_tests.dart:19`); `testDone` sets `result` from the
  event and never reads `isFailure` (`:75-85`), so a device's `result: "error"` already fails;
  `flutter_tests_test.dart:134` and `:272` feed `error` results.
- **Native assets.** `seedNativeAssets` (`workspace/domain/native_assets.dart:15-29`, 72 lines) returns early when the
  worktree's `.dart_tool/hooks_runner/shared` has any `download-*` dir (`_hasDownloads`, `:54`), else copies from the
  first `mainCheckouts` root that has one (`:34-52`: `git worktree list --porcelain`, `rev-parse --git-common-dir`,
  `config --get core.worktree`), else throws a `GateError`. Callers: `gates/domain/deps.dart:222`,
  `feature/presentation/feature_start.dart:164`. Its four tests (`deps_test.dart:185`, `lifecycle_test.dart:140`,
  `step_deps_test.dart:67`, `dependencies_test.dart:42`) seed placeholder `download-*` dirs and no
  `package_config.json`. The root `.dart_tool/package_config.json` gives sqlite3's `rootUri` (a `file://` URI);
  sqlite3 3.9.1's `lib/src/hook/asset_hashes.dart` maps `'libsqlite3mc.x64.linux.so'` to a 64-hex sha256 (line 51);
  `FileStore.read` takes absolute paths; `directIoIssues` (`core/layout/direct_io_rules.dart`) bans `File(` outside
  `workspace/data/`.
- `agent_tools.dart` builds failing entries with `t.file.indexOf('test/')`, which mangles `integration_test/` paths.
  `preflight.dart` is near the 400-line cap and already has `sdk` through `RunAccess`.

## Chains

| Chain | Directory | What | Packages |
| --- | --- | --- | --- |
| 01 | `chains/01-probe_setup` | probe a real device run; setup and doctor (human) | . |
| 02 | `chains/02-plan_rules` | plan-check: integration files, 4 cases, device verify | tool/agentctl |
| 03 | `chains/03-device_runs` | budgets, virtual display, device runs in red/green/`t`, display halts | tool/agentctl |
| 04 | `chains/04-test_side_paths` | `integration_test/` frozen, guarded and counted like `test/` | tool/agentctl |
| 05 | `chains/05-sandbox_preflight` | `XDG_RUNTIME_DIR`, device gate budget, preflight, test/-only pin, exact sqlite3mc seed | tool/agentctl |
| 06 | `chains/06-docs_smoke` | docs, planner skill, real smoke (human) | . |

- 01-01 probe · 01-02 setup doctor
- 02-01 integration test files · 02-02 four cases · 02-03 device verify
- 03-01 device budgets · 03-02 virtual display · 03-03 display stop · 03-04 device tests · 03-05 green verify ·
  03-06 red display · 03-07 display halt · 03-08 agent t · 03-09 prompts
- 04-01 is test · 04-02 snapshots · 04-03 forbid tests · 04-04 refactor scan · 04-05 edit hook
- 05-01 run sh env · 05-02 device gate timeout · 05-03 preflight device · 05-04 test dirs only · 05-05 seed sqlite3mc
- 06-01 docs · 06-02 smoke

## Versions

| Package | From | To | Step |
| --- | --- | --- | --- |
| . | 0.9.4 | 0.9.5 | 01-01 |
| tool/agentctl | 0.95.6 | 0.96.0 | 02-01 |
| tool/agentctl | 0.96.0 | 0.97.0 | 03-01 |
| tool/agentctl | 0.97.0 | 0.98.0 | 04-01 |
| tool/agentctl | 0.98.0 | 0.99.0 | 05-01 |
| . | 0.9.5 | 0.9.6 | 06-01 |

Each agent chain adds behaviour, so `tool/agentctl` goes minor per chain; the human chains change setup and docs only,
so `.` goes patch ([[specs/agentctl_integration_test/notes/d16_versions|D16]]).
