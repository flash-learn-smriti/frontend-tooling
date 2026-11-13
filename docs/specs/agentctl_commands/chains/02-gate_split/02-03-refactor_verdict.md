---
id: 02-03
title: "The refactor verdict; check reads config through ConfigFiles"
packages: [tool/agentctl]
tdd: refactor
decisions: [D17, D18, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/presentation/refactor_verdict.dart
  - tool/agentctl/lib/src/commands/orchestrator_gates.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/check_gate_test.dart test/chain/presentation/chain_run_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(', 'ConfigRepository\(']
commit: "refactor(agentctl): the refactor verdict into gates; check takes ConfigFiles"
---
# 02-03 · The refactor verdict; check reads config through ConfigFiles

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/config_files|ConfigFiles]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

The `tdd: refactor` verdict lives in `gates/presentation/refactor_verdict.dart`, and `check` no longer constructs `ConfigRepository` (A1, A10).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/gates/presentation/refactor_verdict.dart`: `_RefactorVerdict` as `RefactorVerdict`, `_refactorVerdict` as `refactorVerdict`, `_sourcesAt`, `_sourcesNow`, `_packageName`, bodies unchanged.
- `lib/src/commands/orchestrator_gates.dart`: delete them; `check` gains `required ConfigFiles configFiles` and reads `forbid_global` from `configFiles.at(configPath ?? ctx.ws.abs('tool/agentctl/config.yaml')).forbidGlobal().orThrow()` instead of `ConfigRepository(…, files: ctx.ws.files)`; drop the `config_repository.dart` import.
- `lib/agentctl.dart`, the `check` case: pass `configFiles: GetIt.instance<ConfigFiles>()`.
- Tests that call `check(` (`test/check_gate_test.dart`, `CheckGates` in `test/support/chain_run_harness.dart`) pass `configFiles: IoConfigFiles(<the workspace's files>)` so they read the same store as before.

## Don't

- Don't change the self-hosting branch (`forbid_global unreadable: …`) or what `noConfig` checks.
- Don't move `check` itself yet (02-05) or the chain gate (02-04).
