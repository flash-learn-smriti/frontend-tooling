---
id: 06-01
title: "GateRunner: retries, timeouts, cache, override"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.5
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/gates/gate_runner_test.dart
    cases:
      - "a pub.dev host-lookup failure resolves dependencies, sleeps 30 seconds and runs the gate again; a second one throws 'the gate reached for pub.dev twice' (A14)"
      - "a failure without pub.dev is returned after one run, with no resolve and one failing gate row (A14)"
      - "a gate that times out once is launched again and records one watchdog row for its key (A14)"
      - "a gate that times out twice throws 'the gate timed out twice' at 'gate red' for step 01-01 after two watchdog rows (A14)"
      - "the first chain gate gets --no-cache and its row records packages_run and packages_cached; once a chain-gate row is on the ledger the next has none (A14)"
      - "a pending override for the key replaces one gate run with a pass 'overridden: <reason>', records an override row, sets overrideReason and clears it; the next run of the key runs the gate (A14)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/gates/gate_runner_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for GateRunner's retries, timeouts, cache and override"
---
# 06-01 · GateRunner

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

How one gate run is retried, timed out, cached and overridden is pinned on GateRunner over a
fake gates adapter (A14).

## Do

- `gate_runner_test.dart`: GateRunner (`lib/src/chain/presentation/gates/gate_runner.dart`,
  constructor :23) from a `RunUnit`'s `ctx`, `store`, `ws`, `ledger`, `status`, `clock`; `gates`
  a FakeGates (`test/support/chain_run_harness.dart`: `script`, `timeouts`, `failure`, `extra`,
  `calls`); `support` a MockRunSupport (`sleep` advances `u.clock`, `requireProtected`),
  `dependencies` a MockDependencies.
- Two traps from the Facts: seed `/w/.dart_tool/package_config.json` last (after any pubspec), or
  every gate also resolves dependencies; seed no root `pubspec.yaml`, or `pubspecProblems` halts.
- A pub.dev failure is a failing outcome whose output names `pub.dev` with a host-lookup error
  (copy the text from the end-to-end case); a timeout is `FakeGates.timeouts['red'] = n` (exit 124).
- The override case is `RunUnit(gateOverride: GateOverride('01-01/red', 'flaky'))`
  (check the constructor in `lib/src/orchestrator/gate_override.dart`); read `overrideReason` and
  `pendingOverride` from `u.store.value`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/gates/gate_runner_test.dart` unless named:

- "a gate that fails on pub.dev runs again after resolving dependencies, without a fixer", "a gate that fails on pub.dev halts when it fails on pub.dev again, without a fixer" → case 1
- "a gate that fails on pub.dev a test failure without pub.dev in it still gets the fixer" → case 2 (and 06-03)
- "the watchdog a gate that times out once is run again and the run goes on" → case 3
- "the watchdog a gate that times out twice halts naming the gate" → case 4
- `test/e2e/gates/chain_gate_test.dart` "the chain gate and its cache the first chain gate runs every package: --no-cache; a re-run after a fix may use the cache", "the chain gate and its cache a resumed run, which already ran the gate once, uses the cache", "the chain gate and its cache the ledger records how many packages ran and how many were cached" → case 5
- "a one-shot gate override skips the halted unit's gate once and records it", "a one-shot gate override a check halt is overridden at the check" → case 6 (and 04-03, 07-01, 09-04, 11-05)
