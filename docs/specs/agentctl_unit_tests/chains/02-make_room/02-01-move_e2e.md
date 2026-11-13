---
id: 02-01
title: "Move the chain-run tests to test/e2e"
packages: [tool/agentctl]
tdd: none
runner: human
version: 0.81.1
decisions: [D4]
read: []
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/e2e test/chain"
commit: "test(agentctl): move the chain-run tests to test/e2e"
---
# 02-01 · Move the chain-run tests

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

The 26 chain-run files leave the paths the unit tests mirror, with every case name unchanged.

## Do

- First `just step-deps TOPIC=agentctl_unit_tests STEP=02-01` (writes `tool/agentctl` 0.81.1).
- In `tool/agentctl`, `git mv` each file to the same path under `test/e2e/` with
  `chain/presentation/` dropped:
  - `test/chain/presentation/chain_run_test.dart` → `test/e2e/chain_run_test.dart`;
  - `agents/`: `agent_launcher_test`, `budget_guard_test`, `ladder_test`, `lessons_test`;
  - `gates/`: `chain_gate_test`, `gate_runner_test`;
  - `phases/`: `check_phase_test`, `deps_phase_test`, `green_phase_test`,
    `phase_registration_test`, `polish_phase_test`, `red_phase_test`, `snap_phase_test`,
    `step_pipeline_test`;
  - `report/`: `github_reporter_test`;
  - `review/`: `finding_fixer_test`, `review_pipeline_test`, `review_poster_test`, `skeptic_test`;
  - `run/`: `committer_test`, `dependencies_test`, `halt_reporter_test`, `preflight_test`,
    `run_support_test`, `wrap_up_test`.
- Fix the relative imports (`../../../support/…` → `../../support/…`, `../../../_fixture.dart` →
  `../../_fixture.dart`, one level less for `chain_run_test.dart`); `dart fix --apply` if the
  analyzer suggests package imports. Any path a moved file builds from its own location
  (`Directory.current`, `templates/`) is relative to the package, not the file, so it stays.
- Leave `test/chain/presentation/run/deps_applier_test.dart`,
  `test/chain/presentation/step_deps_test.dart` and `test/chain/presentation/gate_argv_test.dart`.
  Remove `test/chain/presentation/{agents,gates,phases,report,review}/` once empty.
- Check: `git diff --stat -M` shows 26 renames and only import lines changed;
  `grep -rhoE "^\s*test\(\s*'[^']*" test/e2e | wc -l` is unchanged from before the move.

## Don't

- Don't rename, split or edit a case; chain 13 deletes these files whole.
- Don't move `test/support/chain_run_harness.dart`: the smoke flows keep it (D26).
