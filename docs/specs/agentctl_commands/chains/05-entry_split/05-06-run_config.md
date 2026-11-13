---
id: 05-06
title: "Run config"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D17, D18, D19, D23]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/run/run_config.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/self_hosting_paths_test.dart test/lock_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): run config and topic root into chain/presentation"
---
# 05-06 · Run config

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/config_files|ConfigFiles]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

`loadRunConfig` and `topicRoot` live in `chain/presentation/run/run_config.dart`; `entry.dart` holds only the run-chain composition (A1, A10).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/chain/presentation/run/run_config.dart`: `RunConfig`, `loadRunConfig`, `topicRoot`. `loadRunConfig(Workspace ws, TrustedRoot root, {required ConfigFiles configFiles})` reads `configFiles.at(p.join(root.dir, 'tool/agentctl/config.yaml'))`; the rest unchanged.
- `lib/src/orchestrator/entry.dart`: delete them, import the new file; `_runChain` calls `loadRunConfig(ws, root, configFiles: IoConfigFiles(ws.files))` (the files it read through before). What's left is `runChainCommand` and `_runChain`, at about 240 lines.
- Repoint `lib/agentctl.dart` (`topicRoot`; import-only). `test/trusted_root_test.dart` passes `configFiles: IoConfigFiles(ws.files)` to `loadRunConfig(`.

## Don't

- Don't move `runChainCommand` or `_runChain` (D19), and don't change `construction_rules.dart`.
