---
id: 05-03
title: "Gate tooling"
packages: [tool/agentctl]
tdd: refactor
decisions: [D16, D20, D23]
read: []
files:
  - tool/agentctl/lib/src/gates/domain/gate_tooling.dart
  - tool/agentctl/lib/src/orchestrator/entry.dart
  - tool/agentctl/lib/src/core/layout/line_cap.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/trusted_root_test.dart test/workflow_git_test.dart test/orchestrator_units_test.dart test/probe_context_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): the gate binary and tooling snapshot into gates/domain"
---
# 05-03 · Gate tooling

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/split_map|split map]] · [[specs/agentctl_commands/notes/move_rules|move rules]].

## Goal

What prepares the sandbox's tooling and the gate binary lives in `gates/domain/gate_tooling.dart`, and `entry.dart` is under the cap and off the allowlist (A1, A11).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `lib/src/gates/domain/gate_tooling.dart`: `requireGateSandbox`, `minBubblewrap`, `trustedHooks`, `snapshotTooling`, `compileAgentctl`, `_compileTrusted`, bodies unchanged (the trusted-root and self-hosting branches included).
- `lib/src/orchestrator/entry.dart`: delete them and import the new file; it ends at about 380 lines.
- `lib/src/core/layout/line_cap.dart`: delete the `'lib/src/orchestrator/entry.dart'` entry.
- Repoint `lib/src/commands/probe_context.dart` (`snapshotTooling`) and the tests (`trusted_root_test.dart`, `workflow_git_test.dart`, `orchestrator_units_test.dart`: `trustedHooks`, `snapshotTooling`, `compileAgentctl`) — import-only.

## Don't

- Don't change what is compiled, from which root, the source hash, or which hooks are copied: the trust rule depends on them.
