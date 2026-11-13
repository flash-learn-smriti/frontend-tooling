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

- [[specs/edit_agentctl/notes/a1_given_self_hosting_true_in_requirements|A1 — Given self_hosting: true in requirements.md]]
- [[specs/edit_agentctl/notes/a2_given_no_self_hosting_key|A2 — Given no self_hosting key]]
- [[specs/edit_agentctl/notes/a3_given_self_hosting_1|A3 — Given SELF_HOSTING=1]]
- [[specs/edit_agentctl/notes/a4_given_the_flag|A4 — Given the flag]]
- [[specs/edit_agentctl/notes/a5_given_the_flag|A5 — Given the flag]]
- [[specs/edit_agentctl/notes/a6_given_the_flag|A6 — Given the flag]]
- [[specs/edit_agentctl/notes/a7_given_the_flag|A7 — Given the flag]]
- [[specs/edit_agentctl/notes/a8_given_the_flag|A8 — Given the flag]]
- [[specs/edit_agentctl/notes/a9_given_the_flag|A9 — Given the flag]]
- [[specs/edit_agentctl/notes/a10_given_the_flag|A10 — Given the flag]]
- [[specs/edit_agentctl/notes/a11_given_agent_self_hosting_1_and|A11 — Given AGENT_SELF_HOSTING=1 and AGENT_PACKAGES=tool/agentctl]]
- [[specs/edit_agentctl/notes/a12_given_agent_self_hosting_1|A12 — Given AGENT_SELF_HOSTING=1]]
- [[specs/edit_agentctl/notes/a13_given_the_flag|A13 — Given the flag]]
- [[specs/edit_agentctl/notes/a14_given_a_tool_agentctl_step_with|A14 — Given a tool/agentctl step with files]]
- [[specs/edit_agentctl/notes/a15_given_the_flag|A15 — Given the flag]]
- [[specs/edit_agentctl/notes/a16_given_the_flag_and_build_runner|A16 — Given the flag and build_runner in]]
- [[specs/edit_agentctl/notes/a17_given_the_flag|A17 — Given the flag]]
- [[specs/edit_agentctl/notes/a18_given_a_step_in_tool_agentctl|A18 — Given a step in tool/agentctl]]
- [[specs/edit_agentctl/notes/a19_given_a_step_in_tool_agentctl|A19 — Given a step in tool/agentctl]]
- [[specs/edit_agentctl/notes/a20_given_changes_under_tool_agentctl|A20 — Given changes under tool/agentctl]]
- [[specs/edit_agentctl/notes/a21_given_a_chain_that_changed_tool|A21 — Given a chain that changed tool/agentctl]]
- [[specs/edit_agentctl/notes/a22_given_the_flag|A22 — Given the flag]]
- [[specs/edit_agentctl/notes/a23_given_tdd_refactor|A23 — Given tdd: refactor]]
- [[specs/edit_agentctl/notes/a24_given_a_tdd_refactor_step|A24 — Given a tdd: refactor step]]
- [[specs/edit_agentctl/notes/a25_given_a_tdd_refactor_step|A25 — Given a tdd: refactor step]]
- [[specs/edit_agentctl/notes/a26_given_two_cases_named_x_in|A26 — Given two cases named x in]]
- [[specs/edit_agentctl/notes/a27_given_a_tdd_refactor_step|A27 — Given a tdd: refactor step]]
- [[specs/edit_agentctl/notes/a29_given_a_tdd_refactor_step|A29 — Given a tdd: refactor step]]
- [[specs/edit_agentctl/notes/a30_given_the_flag|A30 — Given the flag]]
- [[specs/edit_agentctl/notes/a31_given_the_flag|A31 — Given the flag]]
- [[specs/edit_agentctl/notes/a32_given_the_flag|A32 — Given the flag]]
- [[specs/edit_agentctl/notes/a28_given_no_self_hosting_key|A28 — Given no self_hosting key]]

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

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
