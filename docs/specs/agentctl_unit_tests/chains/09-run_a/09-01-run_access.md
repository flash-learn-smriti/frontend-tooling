---
id: 09-01
title: "RunAccess"
packages: [tool/agentctl]
tdd: characterize
version: 0.81.8
decisions: [D2, D15, D16]
read: []
files: []
tests:
  - file: tool/agentctl/test/chain/presentation/run/run_access_test.dart
    cases:
      - "nextUnit of a step that declares version: with no deps commit is 01-01/deps (A17)"
      - "nextUnit of that step once its deps commit of chain 01 exists is 01-01/red (A17)"
      - "nextUnit of a strict step that declares neither version: nor deps: is 01-01/red (A17)"
      - "a commit of chain 02 with the same step and phase does not count for chain 01's nextUnit (A17)"
      - "where is 'preflight' while currentKey is empty, and currentKey otherwise (A17)"
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/chain/presentation/run/run_access_test.dart"
forbid: ['\bprint\(']
forbid_tests: ['chainFixture\(', 'chainRun\(', 'Fixture\.create\(', 'IoShell\(', 'Directory\.systemTemp', '\bProcess\.']
commit: "test(agentctl): unit tests for RunAccess"
---
# 09-01 · RunAccess

Part of [[specs/agentctl_unit_tests/plan|plan]] · [[specs/agentctl_unit_tests/notes/run_unit|RunUnit harness]] ·
[[specs/agentctl_unit_tests/notes/unit_replacement|unit replacement]].

## Goal

The next unit of work and the run's `where`, untested today, are pinned on the RunAccess mixin
(A17).

## Do

- `run_access_test.dart`: a test-local `class _Access with RunAccess { _Access(this.ctx,
  this.store); … }` over a `RunUnit`'s `ctx` and `store`
  (`lib/src/chain/presentation/run/run_access.dart`).
- The plan is `planOf([[planStep(1, 1, 'demo', version: '0.2.0'), planStep(1, 2, 'demo')]])`
  for cases 1, 2 and 4, and `planStep(1, 1, 'demo', tdd: 'strict')` for case 3, given to
  `RunUnit(plan:)`; commits come from `u.commit(…)` (chain `'02'` for case 4).
- `currentKey` is set with `u.store.update((s) => s.copyWith(currentKey: '01-01/red'))`.
- Every case passes on today's code.

## Don't

- Don't change any `lib/` file; a case that fails is a finding to report.

## Replaces

From `test/e2e/run/preflight_test.dart`:

- "the next unit of a format 3 plan whose 01-01 declares a version preflight names 01-01/deps as the next unit of a step that declares version: (A5)" → case 1 (and 11-05)
- "the next unit of a format 3 plan whose 01-01 declares a version preflight names 01-01/red once the step's deps commit exists (A5)" → case 2
- "preflight names 01-01/red for a step that declares neither (A4)" → case 3
- case 4 backs Preflight's resume check (11-05); case 5 backs HaltReporter (09-07) and ChainRun (10-04).
