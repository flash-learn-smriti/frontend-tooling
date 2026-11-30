---
tags:
  - spec
topic: agentctl_integration_test
status: In progress
created: 2026-11-30
issue: "[#775](https://github.com/flash-learn-smriti/smriti-frontend/issues/775)"
estimate_steps: 20
estimate_days: 3
self_hosting: true
coverage_floor: COVERAGE_TBD
planned_steps: 22
planned_days: 2
---
# Agentctl integration test

| | |
| --- | --- |
| **Status** | In progress |
| **Created** | 2026-11-30 |
| **Last updated** | 2026-11-30 |
| **Owner** | Shakleen Ishfar |
| **App version** | 0.12.2+22 |
| **Target version** | _TBD_ |
| **GitHub issue** | [#775](https://github.com/flash-learn-smriti/smriti-frontend/issues/775) |
| **Milestone** | [Core rework](https://github.com/flash-learn-smriti/smriti-frontend/milestone/4) |
| **Branch** | `feat-agentctl_integration_test` |
| **PR** | _none yet_ |
| **Plan** | `plan.md` in this folder — written by `/plan-feature agentctl_integration_test` |

## Progress

<!-- Maintained by `just progress TOPIC=agentctl_integration_test` and the chain wrap-up, which also set the `status`
     property. Don't edit by hand. -->
<!-- progress:start -->
| Chain | What | Status | Steps | Updated |
| --- | --- | --- | --- | --- |
| 01 | Probe setup | Done | 2 | — |
| 02 | Plan rules | Done | 3 | — |
| 03 | Device runs | Done | 9 | — |
| 04 | Test side paths | Done | 5 | — |
| 05 | Sandbox preflight | Ready for review | 5 | 2026-11-30 |
| 06 | Docs smoke | Pending | 2 | — |
<!-- progress:end -->

## Overview

<!-- The problem, who has it, and why now. Two or three short paragraphs a teammate can read cold. -->

Teaches agentctl to plan, gate and run `integration_test` files on a Linux device, so
agent chains can write and verify smoke flows. `plan-check` accepts
`<pkg>/integration_test/**/*_test.dart` in `tests:` and a `verify:` of the form
`cd apps/smriti && flutter test --no-pub -d linux integration_test/<path>_test.dart`. Red
selects and reports cases by name in such a run, and `characterize` works there as it does
for `test/`. The gate sandbox starts Xvfb inside itself and provides `HOME`,
`XDG_RUNTIME_DIR` and a writable `apps/smriti/build/linux` and `.dart_tool`. The network
stays off, so native-asset builds (the sqlite3mc hook) are pre-warmed in the cache. Helper
files under `integration_test/` and `test/harness/` are written by the test-writer,
extended by later steps, frozen like test files and checked by `forbid_tests`. The gate's
time budget covers a cold Linux build plus up to four app launches per file. `mise` /
`tool/setup` pin Xvfb and the Linux desktop toolchain (GTK 3, libsecret, clang, cmake,
ninja). Coverage and the workspace gate keep using `test/` runs only. Self-hosting
(`SELF_HOSTING=1`).

Blocks #696: chains 04–05 of `integration_harness` are planned against this contract
(`docs/specs/integration_harness/notes/agentctl_integration_contract.md` on
`feat-integration_harness`). Leaves out Android, Windows and web device runs, and coverage
from integration runs.

## Functional requirements

<!-- Numbered, one behaviour each. Say what the user can do, not how it is built. -->

1. plan-check accepts `<pkg>/integration_test/**/*_test.dart` in `tests:` for a package with a `linux/` runner, at most 4 cases per file ([[specs/agentctl_integration_test/notes/a1_integration_test_file|A1]]–[[specs/agentctl_integration_test/notes/a3_four_cases|A3]]).
2. plan-check accepts a `verify:` of the form `cd apps/smriti && flutter test --no-pub -d linux integration_test/<path>_test.dart` and rejects other devices and mismatched forms ([[specs/agentctl_integration_test/notes/a4_device_verify|A4]]).
3. Red, green, check and `agentctl t` run an integration file as a [[specs/agentctl_integration_test/notes/device_run|device run]] on a [[specs/agentctl_integration_test/notes/virtual_display|virtual display]] started on demand inside the gate sandbox, and match its cases by name; `characterize` works as for `test/` ([[specs/agentctl_integration_test/notes/a5_device_run|A5]]–[[specs/agentctl_integration_test/notes/a9_device_verify_run|A9]], [[specs/agentctl_integration_test/notes/a14_agent_t|A14]]).
4. Files under `integration_test/` and `test/harness/` are written by the test-writer, extended by later steps' red, frozen like test files and checked by `forbid_tests` ([[specs/agentctl_integration_test/notes/test_side_paths|test-side paths]], [[specs/agentctl_integration_test/notes/a10_integration_frozen|A10]]–[[specs/agentctl_integration_test/notes/a13_refactor_lost_case|A13]]).
5. A step with an integration file gets the [[specs/agentctl_integration_test/notes/device_budgets|device budgets]] ([[specs/agentctl_integration_test/notes/a15_gate_budget|A15]]).
6. The gate sandbox provides `HOME`, `XDG_RUNTIME_DIR` and a writable build directory and `.dart_tool`, with the network off ([[specs/agentctl_integration_test/notes/a16_sandbox_env|A16]]).
7. Setup, doctor and preflight keep the Linux device toolchain, Xvfb, the engine artifacts and the native-asset cache warm ([[specs/agentctl_integration_test/notes/a17_preflight|A17]], [[specs/agentctl_integration_test/notes/a19_doctor|A19]], [[specs/agentctl_integration_test/notes/a21_seed_exact|A21]]).
8. Coverage and the workspace gate keep using `test/` runs only ([[specs/agentctl_integration_test/notes/a18_test_dirs_only|A18]]).
9. A real device run through the gate sandbox works end to end ([[specs/agentctl_integration_test/notes/a20_smoke|A20]]).

## Acceptance examples

<!-- Given/When/Then for the behaviours you care most about, one behaviour note each (template
     `spec_behaviour`), listed here as one link per note. The planner derives the rest with you,
     and every step's tests trace back to one of these. Number them A1, A2, ... -->

- [[specs/agentctl_integration_test/notes/a1_integration_test_file|A1 — An integration test file is accepted]]
- [[specs/agentctl_integration_test/notes/a2_integration_test_rejects|A2 — Integration files outside a Linux runner or misnamed are rejected]]
- [[specs/agentctl_integration_test/notes/a3_four_cases|A3 — An integration file holds at most four cases]]
- [[specs/agentctl_integration_test/notes/a4_device_verify|A4 — A device verify command is accepted, wrong forms are rejected]]
- [[specs/agentctl_integration_test/notes/a5_device_run|A5 — Integration files run on a virtual display, unit files as before]]
- [[specs/agentctl_integration_test/notes/a6_display_start|A6 — The display picks a free number and fails clearly]]
- [[specs/agentctl_integration_test/notes/a7_device_parse|A7 — Cases of a device run are matched by name]]
- [[specs/agentctl_integration_test/notes/a8_characterize_helpers|A8 — Characterize ignores test-side helpers]]
- [[specs/agentctl_integration_test/notes/a9_device_verify_run|A9 — Green runs a device verify command on the display]]
- [[specs/agentctl_integration_test/notes/a10_integration_frozen|A10 — Files under integration_test are frozen after red]]
- [[specs/agentctl_integration_test/notes/a11_edit_hook|A11 — The edit hook treats integration_test as test code]]
- [[specs/agentctl_integration_test/notes/a12_forbid_tests|A12 — forbid_tests covers integration_test]]
- [[specs/agentctl_integration_test/notes/a13_refactor_lost_case|A13 — A refactor cannot lose an integration case]]
- [[specs/agentctl_integration_test/notes/a14_agent_t|A14 — agentctl t fails clearly with no display]]
- [[specs/agentctl_integration_test/notes/a15_gate_budget|A15 — Step gates of a device step get the device budget]]
- [[specs/agentctl_integration_test/notes/a16_sandbox_env|A16 — The gate sandbox gives XDG_RUNTIME_DIR]]
- [[specs/agentctl_integration_test/notes/a17_preflight|A17 — Preflight warms and checks a device chain]]
- [[specs/agentctl_integration_test/notes/a18_test_dirs_only|A18 — Workspace gate and coverage keep test/ only]]
- [[specs/agentctl_integration_test/notes/a19_doctor|A19 — Setup installs and doctor checks the Linux device toolchain]]
- [[specs/agentctl_integration_test/notes/a20_smoke|A20 — A real device run through the gate sandbox]]
- [[specs/agentctl_integration_test/notes/a21_seed_exact|A21 — The seed copies the locked sqlite3mc download]]

## States

<!-- Empty, loading, error, offline, first-run, one item, hundreds of items. -->

- **No integration file in a step:** every run, gate and budget behaves exactly as today.
- **No display:** Xvfb missing or failing — a gate halts with no fixer ([[specs/agentctl_integration_test/notes/d14_display_halts|D14]]); `agentctl t` fails clearly ([[specs/agentctl_integration_test/notes/d5_agent_t|D5]]); preflight of a device chain stops first ([[specs/agentctl_integration_test/notes/a17_preflight|A17]]).
- **Offline:** always; the warm state comes from setup and the seeded cache ([[specs/agentctl_integration_test/notes/d8_warm_state|D8]]).
- **Cold build:** the first device run of a worktree builds `build/linux` from scratch, inside `device_file_minutes`.
- **Several files:** one device command per integration file, each with its own display.

## Breakpoints

<!-- What differs between mobile (< 600), tablet (< 1024) and desktop — and what doesn't. -->

Not applicable: no UI. The Xvfb screen is 1920×1080; flows set their own sizes.

## Deletions and replaced behaviour

<!-- Existing widgets, routes, strings, tables or shortcuts this removes or changes. -->

- plan-check's "not under a listed package's test/" rule widens to `integration_test/`; `-d` and `-x` stop being read as test paths in `verify:`.
- `Change.isTest`, the freeze snapshot, `forbid_tests`, the refactor scan and `pre_edit.sh` widen to `integration_test/`.
- `Budgets.gateTimeout` gains a device case; `run.sh` gains `XDG_RUNTIME_DIR`.
- [[workflow_not_included#Frame timing (deferred)|Frame timing]]'s "headless Xvfb inside the gate sandbox" stops being future work; frame timing itself stays deferred.
- Nothing is removed.

## Non-functional requirements

<!-- Performance (120 fps), accessibility, offline, analytics. Coverage ≥ 90 % per chain is the default. -->

- ≥ 90 % line coverage on every new or changed lib file (per chain); `tool/agentctl` coverage stays at or above `coverage_floor`.
- Budgets are minutes in `config.yaml`, never asserted as wall-clock in tests ([[specs/agentctl_integration_test/notes/device_budgets|device budgets]]).
- No network inside the gate sandbox, unchanged.

## Out of scope

<!-- What this change explicitly does not do. -->

[[specs/agentctl_integration_test/notes/d17_out_of_scope|D17 — Out of scope]].

## Wireframes

<!-- Put images in this spec's assets/ folder and embed them: ![[specs/agentctl_integration_test/assets/mobile.png]].
     Sketch with Excalidraw ("Create new drawing and embed into active document"); it lands in
     assets/ with an SVG export beside it. Flows and state machines: a mermaid block instead. -->

## Open questions

<!-- Anything you already know is undecided. The planner will grill you on the rest. -->

- What the manual probe finds ([[specs/agentctl_integration_test/notes/probe_findings|probe findings]]); a "no" re-plans the steps it names.

## Decisions

Settled during planning — see the **Decisions** list of links in `plan.md` beside this note.
