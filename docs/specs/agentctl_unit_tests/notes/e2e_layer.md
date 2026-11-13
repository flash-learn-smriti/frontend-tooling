---
tags:
  - spec-note
topic: agentctl_unit_tests
kind: term
---
# end-to-end layer

The few tests that run a whole chain over a real git repository, through
`tool/agentctl/test/support/chain_run_harness.dart` (`chainFixture()`, `chainRun(…)`). After this
feature it is five smoke flows, one file each, so they run in parallel.

Where it lives: `tool/agentctl/test/e2e/`.

## Facts

- Chain 02 moves the 26 chain-run files of `test/chain/presentation/**` (every file there except
  `run/deps_applier_test.dart`, `step_deps_test.dart` and `gate_argv_test.dart`) to the same path
  under `test/e2e/` (`test/chain/presentation/agents/ladder_test.dart` →
  `test/e2e/agents/ladder_test.dart`; `test/chain/presentation/chain_run_test.dart` →
  `test/e2e/chain_run_test.dart`), case names unchanged. Chain 13 deletes them.
- The smoke files (chain 12): `test/e2e/happy_path_test.dart` (A19),
  `test/e2e/halt_and_resume_test.dart` (A20), `test/e2e/review_fix_test.dart` (A21),
  `test/e2e/test_dispute_test.dart` (A22), `test/e2e/self_hosted_step_test.dart` (A23); one case each.
- `test/test_layers_test.dart` (13-05) holds the budget (A24): `chainRun(` only under `test/e2e/`
  and in `test/agentctl_codegen_test.dart` and `test/trusted_root_test.dart`; exactly five
  `test(` cases under `test/e2e/`.

## Decisions

D4, D8, D9, D19.
