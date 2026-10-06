---
tags:
  - spec
topic: edit_agentctl
status: Planned
created: 2026-10-06
issue: "[#258](https://github.com/Shakleen/smriti-frontend/issues/258)"
estimate_steps: 28
estimate_days: 3
planned_steps: 0
planned_days: 1
---
# Edit agentctl

| | |
| --- | --- |
| **Status** | Planned |
| **Created** | 2026-10-06 |
| **Last updated** | 2026-10-06 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.6.0+2 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#258](https://github.com/Shakleen/smriti-frontend/issues/258) |
| **Milestone** | [Orchestrator v5: maintainable agentctl](https://github.com/Shakleen/smriti-frontend/milestone/3) |
| **Branch** | `feat-edit_agentctl` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature edit_agentctl` |

## Progress

<!-- Maintained by `just progress TOPIC=edit_agentctl` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
_Not planned yet._
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Adds a per-feature flag, `self_hosting: true` in the spec's `requirements.md`
frontmatter, read by `feature-start`, `plan-check` and every chain run. Under the flag a
step may name `packages: [tool/agentctl]` and change anything under `tool/agentctl/`
(lib, bin, test, prompts, templates, hooks, sandbox, config); the rest of `tool/`,
`docs/`, `.claude/`, `justfile` and the workspace config stay protected and still need a
human chain. Trust: the orchestrator, the compiled gate binary, the hooks and
`sandbox/run.sh` that a chain executes come from the merge-base of the feature branch
with `dev`, never from the worktree, HEAD or a lower chain's PR, so no chain ever runs
code an agent wrote until a human merged it (`snapshotTooling`, `compileAgentctl` read
that commit; `Repo.protectedChanges` and the restart-on-agentctl-change check exempt
`tool/agentctl` under the flag). Plumbing the flag must open: the gate sandbox mounts
`tool/agentctl` read-write; the step scope (`StepContext`) and the `check` gate count
changes under it; the quick gate and the chain gate stop skipping it; the dependency
hook resolves `tool/agentctl/pubspec.yaml` outside the sandbox like a package pubspec;
and when the pubspec lists `build_runner`, the orchestrator runs agentctl's codegen
inside the gate sandbox (changed in planning, D11) after each agent phase and puts the generated files in the phase
commit (`verify:` still may not run codegen). Adds the agentctl gate: at red, green,
polish and check only the test files the step names or touched run (`dart analyze` plus
`dart test <files>` in `tool/agentctl`); the chain gate runs the whole suite once. Adds
`tdd: refactor`, in any package (D16), for the move-and-split steps of this milestone: no red phase, `tests:`
empty, `lib/` and `test/` may both change, test files may be moved or split, and the
`check` gate requires every test case name present in the package at the step's start
to exist and pass at its end (a snapshot taken at the step's start replaces the red
snapshot; adding cases is allowed, deleting or renaming one halts). `plan-check` holds
a `refactor` step to the usual size rules. Without the flag nothing changes. Built in an
interactive session (one chain, all steps `runner: human`), since chains cannot touch
`tool/` until it lands. Leaves out the refactor itself.

## Functional requirements

Terms: [[specs/edit_agentctl/notes/self_hosting|self hosting]], [[specs/edit_agentctl/notes/trusted_root|trusted root]], [[specs/edit_agentctl/notes/agentctl_gate|agentctl gate]], [[specs/edit_agentctl/notes/refactor_mode|tdd: refactor]].

1. A feature opts in with `self_hosting: true` in its `requirements.md` frontmatter, written by
   `just feature-start … SELF_HOSTING=1`. Absent means off.
2. Under the flag an agent step may name `packages: [tool/agentctl]` and change any file under
   `tool/agentctl/`; every other protected path stays protected. Without the flag plan-check
   rejects an agent step on `tool/agentctl`.
3. Under the flag everything a chain executes or reads from `tool/agentctl` — the orchestrator
   process, the gate binary, hooks, `sandbox/run.sh`, prompts, templates and `config.yaml` —
   comes from the merge-base of `HEAD` with `origin/dev`, prepared by a protected launcher
   outside `tool/agentctl`. Without the flag the run is as today (`HEAD` and the working tree).
4. Under the flag the write paths open for `tool/agentctl` only: agent settings, the edit hook,
   the gate sandbox, the protected-path checks, the step scope, the commit scope and the
   dependency hook. A `tool/agentctl` step's `files:` lists every hand-written non-test file it
   changes, not only `lib/`.
5. Under the flag, when `tool/agentctl/pubspec.yaml` lists `build_runner`, the orchestrator runs
   its codegen after each agent phase that changed `tool/agentctl`, inside the gate sandbox (no
   network, only `tool/agentctl` writable), and the generated files go into that phase's commit.
6. The agentctl gate: a step in `tool/agentctl` is tested with `dart test` (not `flutter test`)
   and analyzed with `dart analyze --fatal-infos`; per step only the named and touched test files
   run; the quick gate includes it; the chain gate runs its whole suite once when the chain
   changed it.
7. `tdd: refactor`, in any package: no red phase, no `tests:`, `lib/` and `test/` may both change
   and tests may move or split. At check every test case name present in the package at the
   step's start must still exist and the package's assertion count must not drop (else halt), and
   the modified test files plus those importing a modified lib file must pass (else the fixer runs).
8. `docs/guides/planning.md`, `docs/workflow/workflow_enforcement.md`, the `/plan-feature` skill
   and the `plan-critic` agent describe the flag, the trust rule and the mode.
9. Under the flag every `justfile` recipe that takes `TOPIC` runs agentctl through the launcher, so
   no recipe runs agent-written agentctl outside a sandbox; `just plan-check` and
   `just agentctl-test` still run the worktree's code on purpose.

## Acceptance examples

- **A1** — Given `self_hosting: true` in requirements.md, when plan-check runs an agent step with `packages: [tool/agentctl]`, then it reports no issue about the package.
- **A2** — Given no `self_hosting` key, when plan-check runs an agent step with `packages: [tool/agentctl]`, then it reports `tool/agentctl needs self_hosting: true`; a `runner: human` step naming `tool/agentctl` still passes.
- **A3** — Given `SELF_HOSTING=1`, when `feature-start` creates requirements.md, then its frontmatter has `self_hosting: true`; without it the key is absent and the flag reads false.
- **A4** — Given the flag, when a chain run starts and `HEAD`'s `sandbox/run.sh` and `hooks/pre_edit.sh` differ from the merge-base's, then the tooling snapshot holds the merge-base's bytes; without the flag it holds `HEAD`'s.
- **A5** — Given the flag, when the worktree's `tool/agentctl/lib` differs from the merge-base, then the gate binary is compiled from the trusted root's sources and its stamp ignores the worktree.
- **A6** — Given the flag, when the worktree's `config.yaml` budgets, a prompt or a template differ from the merge-base, then the run uses the trusted root's versions.
- **A7** — Given the flag, when `just chain` or `just feature-run` starts, then the launcher prepares the trusted root at the merge-base, compiles it and execs that binary, never `dart run` of the worktree; a run under the flag with no `AGENT_TRUSTED_ROOT`, or a trusted binary started where the committed flag is off, fails before any git or GitHub call; a root at an older merge-base exits 75 so the launcher moves it; without the flag the recipes run as today.
- **A8** — Given the flag, when `tool/agentctl/**` is modified, then neither the startup protected-path check nor the after-agent check fires; a modified `tool/agentctl/analysis_options.yaml`, `tool/check_import_boundaries.sh`, `justfile` or `docs/` file still fails or halts.
- **A9** — Given the flag, when preflight changes the merge-base's `tool/agentctl` tree, then the run exits 75; when only `HEAD`'s `tool/agentctl` changes (a lower chain merged up), it continues.
- **A10** — Given the flag, then the agent settings deny writes to every entry of `tool/` except `tool/agentctl` (and to every other protected path); without the flag `tool` is denied whole.
- **A11** — Given `AGENT_SELF_HOSTING=1` and `AGENT_PACKAGES=tool/agentctl`, when an agent edits `tool/agentctl/lib/x.dart`, then `pre_edit.sh` allows it; `tool/setup/x.sh` and `justfile` are denied; without the variable `tool/agentctl/lib/x.dart` is denied.
- **A12** — Given `AGENT_SELF_HOSTING=1`, inside `run.sh` a write to `tool/agentctl/lib/x.dart` succeeds and a write to `tool/check_import_boundaries.sh` fails; without it both fail.
- **A13** — Given the flag, when an agent changed or created files under `tool/agentctl`, then the step's agent changes include them and the phase commit stages them.
- **A14** — Given a `tool/agentctl` step with `files: [tool/agentctl/lib/a.dart]`, when its agent also changed `tool/agentctl/config.yaml`, then check fails naming it; with `config.yaml` in `files:` it passes; generated files and `pubspec.yaml` never need listing.
- **A15** — Given the flag, when an agent saves `tool/agentctl/pubspec.yaml`, then the post-edit hook resolves it through `agentctl deps`; a `path:` dependency in it is a pubspec problem.
- **A16** — Given the flag and `build_runner` in `tool/agentctl/pubspec.yaml`, when an agent phase that changed `tool/agentctl` ends, then the orchestrator runs `dart run build_runner build -d` in `tool/agentctl` and the generated files are in that phase commit; without `build_runner`, or when this phase changed nothing there, no codegen runs.
- **A17** — Given the flag, when the orchestrator runs agentctl codegen, then it runs through the tooling snapshot's `run.sh` with `AGENT_SELF_HOSTING=1` (gate sandbox, no network), never directly on the host.
- **A18** — Given a step in `tool/agentctl`, when the red gate runs, then it runs `dart test --reporter json <files>` in `tool/agentctl` and judges each case as for `flutter test`.
- **A19** — Given a step in `tool/agentctl`, when polish `--verify` runs, then it runs `dart analyze --fatal-infos` and `dart test` on the step's named and touched test files only, not the whole suite.
- **A20** — Given changes under `tool/agentctl`, when the quick gate runs, then it analyzes `tool/agentctl` and tests its touched test files.
- **A21** — Given a chain that changed `tool/agentctl`, when the chain gate runs, then it runs `dart analyze --fatal-infos` and the full `dart test` there once, and a failure gets a fixer scoped to `tool/agentctl`; a chain that did not change it skips both.
- **A22** — Given the flag, when plan-check reads an agent step's `verify:` in `tool/agentctl`, then `cd tool/agentctl && dart test` without a file and `just agentctl-test` are rejected, and `cd tool/agentctl && dart test test/x_test.dart` passes.
- **A23** — Given `tdd: refactor`, when plan-check runs, then a step with no `tests:` and 1–3 `files:` passes in any package; one with `tests:`, `stubs:`, `goldens:` or `passes_at_red:` is rejected.
- **A24** — Given a `tdd: refactor` step, when the chain runs it, then red is skipped, the implementer may edit, move and split test files (the edit hook and the green gate allow it), and polish and check follow.
- **A25** — Given a `tdd: refactor` step, when a case moved to another file or group keeps its name, then check passes; when a case was renamed or deleted, then check halts naming it; an added case is fine.
- **A26** — Given two cases named `x` in the package at the step's start and one at its end, when check runs, then it halts naming `x`.
- **A27** — Given a `tdd: refactor` step, when a test file it modified, or one importing a lib file it modified or deleted, has a failing case, then check fails naming it and the fixer runs; test files of the package that neither changed nor import a changed lib file are not run.
- **A29** — Given a `tdd: refactor` step, when the package's total assertion count at its end is lower than at its start, then check halts naming `weakened_tests`.
- **A30** — Given the flag, when a step lists `read: [tool/agentctl/lib/src/spec.dart]`, then the brief does not inline it and the agent may read it whole; without the flag it is inlined as today.
- **A31** — Given the flag, when the check gate runs, then `forbid_global` comes from the trusted root's `config.yaml` and `forbid:` patterns apply to every added non-test line under `tool/agentctl` (hooks, prompts, config included); a missing trusted config fails the gate.
- **A32** — Given the flag, when a phase commit is written, then its message comes from the trusted root's `templates/commit.md`, so an agent's edit to that template cannot change the commit's trailers.
- **A28** — Given no `self_hosting` key, when a chain runs, then snapshot, compile, settings, hooks, sandbox, protected-path checks, scope and plan-check behave as before this feature.

## States

Not a UI feature. The states that matter are the flag's: absent or `false` (today's behaviour,
A28), `true` (A1–A22). A self-hosted run whose trusted root is missing or at a stale merge-base
fails before any git or GitHub call (A7).

## Breakpoints

None: no UI.

## Deletions and replaced behaviour

- Under the flag: `compileAgentctl` no longer reads the working tree, `snapshotTooling` no longer
  reads `HEAD`, and prompts, templates and `config.yaml` are no longer read from the worktree.
- The quick gate's `tool/agentctl` exclusion and `testPackages`' exclusion of it are replaced by
  the agentctl gate (A20, A21).
- plan-check no longer accepts an agent step on `tool/agentctl` without the flag (A2).

## Non-functional requirements

- No chain ever executes `tool/agentctl` code an agent wrote until a human merged it into `dev`.
- Every new branch of behaviour is pinned by a named test case. The ≥ 90 % diff-coverage rule
  does not apply to this human chain: nothing measures agentctl coverage until
  `agentctl_test_pyramid`.
- A refactor step's check runs only the test files it selects (A27): the whole agentctl suite
  takes about 9 minutes.

## Out of scope

- The refactor of agentctl itself (`agentctl_foundation` onward).
- Coverage for `tool/agentctl` (`agentctl_test_pyramid`).
- Trusting the merge-base without the flag: a non-self-hosted feature keeps running `HEAD`'s
  tooling.
- `just plan-check` and `just agentctl-test` still run the worktree's agentctl: a human runs them to
  test the new code, as `just test` runs agent-written package code.
- Rewriting the workflow docs (`agentctl_docs`).

## Wireframes

None.

## Open questions

None open; see the Decisions table.

## Decisions

Settled during planning — see the **Decisions** table in `plan.md` beside this note.
