---
id: 13-02
title: "Delete the phases and gates end-to-end files"
packages: [tool/agentctl]
tdd: none
runner: human
decisions: [D3, D26]
read: []
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/phases test/chain/presentation/gates test/e2e"
commit: "test(agentctl): delete the phases and gates end-to-end files"
---
# 13-02 · Delete the phases and gates end-to-end files

Part of [[specs/agentctl_unit_tests/plan|plan]] · a [[specs/agentctl_unit_tests/notes/human_chain|human chain]] step ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]] · [[specs/agentctl_unit_tests/notes/e2e_layer|end-to-end layer]].

## Goal

The phases and gates end-to-end files are gone, and every case they held has a named replacement (A25).

## Do

- First `just step-deps TOPIC=agentctl_unit_tests STEP=13-02`.
- In `tool/agentctl/test/e2e/`, `git rm` gates/chain_gate_test.dart gates/gate_runner_test.dart phases/check_phase_test.dart phases/deps_phase_test.dart phases/green_phase_test.dart phases/phase_registration_test.dart phases/polish_phase_test.dart phases/red_phase_test.dart phases/snap_phase_test.dart phases/step_pipeline_test.dart.
- Check every row below: each replacement case exists under its step's test file
  (`grep -rF` the name). A missing one is a finding: add it by hand before deleting.
- Remove any `test/e2e/{phases,gates}/` directory left empty, and any helper in
  `test/support/chain_run_harness.dart` no test uses any more (D26).
- Paste the table below into the PR body, as the record A25 asks for.

## Don't

- Don't delete a smoke file (`test/e2e/*_test.dart` added in 12-03 and 12-04) or a unit test.
- Don't delete a file whose table has a row without a replacement.

## Replaces


### `test/e2e/gates/chain_gate_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a chain gate red only in tests gets one scoped fixer per failing package | 06-03 "a chain gate red only in tests climbs one fixer per failing package with that package and the quick gate since HEAD, then re-runs the gate and commits that rung (A14)" |
| a run has no goal gate: the chain gate is the only workspace gate | 06-03 "a green chain gate runs once with key chain-gate and commits 'chore(topic): chain 01 green' with phase chain-gate and no rung; an existing chain-gate commit skips it all (A14)" |
| the chain gate and its cache a resumed run, which already ran the gate once, uses the cache | 06-01 "the first chain gate gets --no-cache and its row records packages_run and packages_cached; once a chain-gate row is on the ledger the next has none (A14)" |
| the chain gate and its cache a verdict that differs only in what was cached is the same failure | 06-06 "a verdict that differs only in what was cached is the same failure (A14)" |
| the chain gate and its cache the first chain gate runs every package: --no-cache; a re-run after a fix may use the cache | 06-01 "the first chain gate gets --no-cache and its row records packages_run and packages_cached; once a chain-gate row is on the ledger the next has none (A14)" |
| the chain gate and its cache the ledger records how many packages ran and how many were cached | 06-01 "the first chain gate gets --no-cache and its row records packages_run and packages_cached; once a chain-gate row is on the ledger the next has none (A14)" |

### `test/e2e/gates/gate_runner_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a gate that fails on pub.dev a test failure without pub.dev in it still gets the fixer | 06-01 "a failure without pub.dev is returned after one run, with no resolve and one failing gate row (A14)"; 06-03 "a chain gate red outside tests climbs one fixer with key chain-gate and the failure as prior (A14)" |
| a gate that fails on pub.dev halts when it fails on pub.dev again, without a fixer | 06-01 "a pub.dev host-lookup failure resolves dependencies, sleeps 30 seconds and runs the gate again; a second one throws 'the gate reached for pub.dev twice' (A14)" |
| a gate that fails on pub.dev runs again after resolving dependencies, without a fixer | 06-01 "a pub.dev host-lookup failure resolves dependencies, sleeps 30 seconds and runs the gate again; a second one throws 'the gate reached for pub.dev twice' (A14)" |
| a one-shot gate override a check halt is overridden at the check | 06-01 "a pending override for the key replaces one gate run with a pass 'overridden: <reason>', records an override row, sets overrideReason and clears it; the next run of the key runs the gate (A14)" |
| a one-shot gate override does not stop at a halt that a re-run would repeat | 11-05 "a re-run with an override for the halted unit does not stop as nothing changed (A17)" |
| a one-shot gate override is an error without a halt for that unit | 06-05 "with no halt on record the override is refused with 'no halt on record for 01-01/red' (A14)"; 06-05 "a halt about 01-01/red refuses an override of 01-01/green, naming 01-01/red (A14)" |
| a one-shot gate override is an error without a reason | 06-05 "a blank or whitespace reason is refused with 'an override needs a reason' (A14)" |
| a one-shot gate override is never allowed for the chain gate or a snap | 06-05 "chain-gate and 01-01/snap are refused naming the key, while 01-01/red, green, polish and check pass that check (A14)" |
| a one-shot gate override is not allowed over a halt that no gate verdict caused | 06-05 "a halt that is not overridable is refused as not a gate verdict (A14)" |
| a one-shot gate override is not allowed over a scope halt | 06-05 "a halt that is not overridable is refused as not a gate verdict (A14)" |
| a one-shot gate override skips the halted unit's gate once and records it | 04-03 "a pending override for the key runs the gate before any agent and returns rung 0 (A12)"; 06-01 "a pending override for the key replaces one gate run with a pass 'overridden: <reason>', records an override row, sets overrideReason and clears it; the next run of the key runs the gate (A14)"; 07-01 "an overridden unit adds agent:overridden and a ## Overrides section naming the key and the reason to the PR body (A16)"; 09-04 "commitPhase sends the override reason as the Override trailer, then clears it and current.json, refreshes the commits, pushes the branch and returns the sha (A17)"; 11-05 "a valid override deletes the halt record and becomes the pending override (A17)" |
| the watchdog a gate that times out once is run again and the run goes on | 06-01 "a gate that times out once is launched again and records one watchdog row for its key (A14)" |
| the watchdog a gate that times out twice halts naming the gate | 06-01 "a gate that times out twice throws 'the gate timed out twice' at 'gate red' for step 01-01 after two watchdog rows (A14)" |
| the watchdog a timed-out agent is followed by a fresh session, never a resume | 03-04 "a watchdog-killed agent restarts in a new session whose prompt says an earlier session was stopped, with one watchdog row and no sleep (A12)" |
| the watchdog an agent that times out again and again is given up on | 03-04 "an agent the watchdog kills on every launch is given up on after the per-call cap, never resumed (A12)" |

### `test/e2e/phases/check_phase_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a check failure outside the step halts without an agent | 05-06 "outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)" |
| a check that reports only a forbid match still goes to the fixer | 05-06 "a check that reports only a forbid match climbs the fixer (A13)" |
| a check that reports pubspec_edits halts the step without a fixer (A9) | 05-06 "outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)"; 09-07 "a halt a human must fix deletes current.json and saves the chain's halt record with the current key, where, reason, exhausted, overridable, the report and the halt state (A16)" |
| a red check gets the fixer and a check-fix commit | 05-06 "a check with missing cases climbs the fixer on 01-01/check with the gate as prior, commits 'fix(demo): 01-01 check' with phase check-fix and the rung, then the done commit (A13)" |
| lost_cases halts the run without an agent (A25, A26, A29) | 05-06 "outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)" |
| weakened_tests halts the run without an agent (A25, A26, A29) | 05-06 "outside_packages, undeclared_images, lost_cases, weakened_tests and pubspec_edits each throw a non-overridable Halt at '01-01 check' with no climb and no commit (A13)" |

### `test/e2e/phases/deps_phase_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a failing pub add halts the step at deps with pub's output, no red and no override (A6) | 05-02 "a failing pub add throws a non-overridable Halt at '01-01 deps' carrying pub's output, with no resolve and no commit (A13)" |
| a step whose deps commit exists runs no pub on a resumed run (A5) | 05-02 "appliesTo is true only for a step that declares deps: or version:, and isDone only once a deps commit of the step is in the chain (A13)" |
| a step with neither key gets no deps commit (A4) | 05-02 "appliesTo is true only for a step that declares deps: or version:, and isDone only once a deps commit of the step is in the chain (A13)" |
| commits the step's deps and version as Agent-Phase deps before red (A1, A3) | 05-02 "a step with deps: and version: runs pub remove then pub add in packages/demo, rewrites version: 0.2.0 and commits 'build(demo): 01-01 deps and version' with phase deps (A13)" |
| resolves dependencies after applying them and before the commit (A1) | 05-02 "dependencies are resolved after pub add and before the commit, whose scope allows only pubspec.lock and packages/demo/pubspec.yaml (A13)" |

### `test/e2e/phases/green_phase_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a human fix after a halt re-runs that phase gate first | 04-03 "with gateFirst the gate runs before any agent and a pass returns rung 0 (A12)"; 05-01 "when the step's last commit is a human one, only the first phase run gets gateFirst true (A13)"; 05-04 "an implementer_wrong ruling climbs again from the disputed rung with the ruling in the brief, and only the first climb gets gateFirst (A13)" |
| a test dispute ruled test_wrong commits a red-fix, then green | 05-04 "a test_wrong ruling climbs 01-01/green/red-fix as test-writer with red --fix, commits 'test(demo): 01-01 correct a pinned test' staging only test files, records the ruling and the dispute, then climbs green again (A13)" |
| test disputes a dispute without a test file runs the step's test files | 04-05 "a dispute with no test file, or one the step does not own, runs the step's own test files (A12)" |
| test disputes a file the step does not own is replaced by its test files | 04-05 "a dispute with no test file, or one the step does not own, runs the step's own test files (A12)" |
| test disputes a second dispute in a step continues, a third halts | 05-04 "with disputes_per_step 2 the third dispute throws 'test dispute 3 in one step' after two arbitrations, and with 1 the second does (A13)" |
| test disputes disputes_per_step: 1 halts on the second dispute | 05-04 "with disputes_per_step 2 the third dispute throws 'test dispute 3 in one step' after two arbitrations, and with 1 the second does (A13)" |
| test disputes the arbiter's brief holds the disputed test's own output | 04-05 "arbitrate runs the t gate on the disputed test file as '<id>/green/arbiter' and puts that run's output in the arbiter's brief (A12)" |

### `test/e2e/phases/phase_registration_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a strict step with goldens runs the red, green, snap, polish and check gates in that order (A5) | 05-01 "phases given out of order run once each in ascending order, each with gateFirst false (A13)"; 05-05 "appliesTo is true only for a step with goldens:, isDone once a snap commit exists, and the order is 30 (A13)" |
| a strict step without goldens runs no snap gate (A5) | 05-01 "a phase whose appliesTo is false or whose isDone is true is not run (A13)"; 05-05 "appliesTo is true only for a step with goldens:, isDone once a snap commit exists, and the order is 30 (A13)" |
| the run scope holds six phases, one of each kind (A5) | 05-01 "the run scope holds six phases, one of each kind (A5)" |
| the step pipeline of the run scope holds the phases in that order (A5) | 05-01 "the step pipeline of the run scope holds the phases in that order (A5)" |

### `test/e2e/phases/polish_phase_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| polish a clean step runs one polish gate invocation, which verifies | 05-05 "a passing 'polish topic 01-01 --then-verify' commits 'style(demo): 01-01 polish' with no rung and no climb (A13)" |
| polish a step with diagnostics gets the lint-fixer, then the separate --verify | 05-05 "a failing first polish gate climbs the lint-fixer with the --verify gate and the failure as prior, and commits with that rung (A13)" |

### `test/e2e/phases/red_phase_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a characterize step a failing characterize case halts even when the test-writer reports done (A48) | 04-04 "a haltIf halt is thrown even when the agent reported done (A12)" |
| a characterize step a failing characterize case halts the chain with its output and no implementer (A48) | 04-04 "a haltIf halt after the gate is thrown with no further attempt (A12)"; 05-03 "the characterize haltIf is a Halt at 01-01/red with the gate's summary and the failing case for a non-empty characterize_failing, and null for an empty one (A13)" |
| a characterize step a resumed characterize step after red does not launch the implementer (A47) | 05-01 "a phase whose appliesTo is false or whose isDone is true is not run (A13)"; 05-01 "when the step's last commit is a human one, only the first phase run gets gateFirst true (A13)"; 05-03 "appliesTo is true for strict and characterize and false for refactor and none; isDone once a red commit of the step is in the chain (A13)"; 05-04 "appliesTo is false only for a characterize step; isDone once a green commit of the step exists (A13)" |
| a characterize step goes from red to polish without launching an implementer (A47) | 05-03 "a strict step climbs 01-01/red as test-writer with the red gate and the step's packages, then commits 'test(demo): 01-01 pin step 01-01' with phase red and the rung (A13)"; 05-03 "the characterize red brief calls a failing case a finding and names no red self-check (A13)"; 05-04 "appliesTo is false only for a characterize step; isDone once a green commit of the step exists (A13)" |
| a characterize step the test-writer's red brief asks for no pubspec change or version bump (A19) | 05-03 "strict and characterize red briefs say dependencies and versions are the plan's and name test_dispute, with no pubspec bullet or version bump (A13)" |
| a characterize step the test-writer's red brief says the workflow applied deps: and version: and names test_dispute (A19) | 05-03 "strict and characterize red briefs say dependencies and versions are the plan's and name test_dispute, with no pubspec bullet or version bump (A13)" |

### `test/e2e/phases/snap_phase_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a step that declares goldens gets a snap commit between green and polish | 05-05 "appliesTo is true only for a step with goldens:, isDone once a snap commit exists, and the order is 30 (A13)"; 05-05 "a passing snap marks the gate phase 01-01/snap, runs the snap gate and commits 'test(demo): 01-01 goldens' with phase snap (A13)"; 06-03 "runBench runs the bench gate and writes its JSON to the chain's bench file; an existing file or a broken outcome writes nothing (A14)" |
| a step that declares goldens halts when a golden image changes outside snap | 09-04 "a red phase commit with a pending golden image throws a Halt at the step naming the image and never commits (A17)"; 09-04 "a snap phase commit takes a pending golden image (A17)" |
| a step that declares goldens the in-progress and halt records go through ws.files | 09-02 "markGatePhase writes the gate's in-progress record through ws.files (A17)"; 09-07 "a halt a human must fix deletes current.json and saves the chain's halt record with the current key, where, reason, exhausted, overridable, the report and the halt state (A16)" |

### `test/e2e/phases/step_pipeline_test.dart`

| End-to-end case | Replacement |
| --- | --- |
| a refactor step (guard) a strict step still runs red first (A28) | 05-01 "phases given out of order run once each in ascending order, each with gateFirst false (A13)"; 05-03 "appliesTo is true for strict and characterize and false for refactor and none; isDone once a red commit of the step is in the chain (A13)" |
| a refactor step a refactor step skips red and runs green, polish and check (A24) | 05-01 "a phase whose appliesTo is false or whose isDone is true is not run (A13)"; 05-03 "appliesTo is true for strict and characterize and false for refactor and none; isDone once a red commit of the step is in the chain (A13)" |
| a refactor step every agent launch of a refactor step carries AGENT_TDD=refactor (A24) | 03-04 "a launch for a step carries AGENT_TDD set to the step's tdd (A12)" |
| a refactor step the green gate of a refactor step accepts test edits (A24) | 06-06 "the green gate of a refactor step accepts test edits (A24)" |
| a refactor step the refactor green brief allows moving and splitting tests and forbids changing assertions (A24) | 05-04 "the refactor green brief allows moving and splitting tests and forbids changing an assertion (A13)" |
