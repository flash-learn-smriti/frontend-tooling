---
id: 09-04
title: "The chain gate, review and fixer build GateCalls"
packages: [tool/agentctl]
tdd: refactor
decisions: [D6, D24]
read: []
files:
  - tool/agentctl/lib/src/chain/presentation/gates/chain_gate.dart
  - tool/agentctl/lib/src/chain/presentation/review/review_pipeline.dart
  - tool/agentctl/lib/src/chain/presentation/review/finding_fixer.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/chain/presentation/gates/chain_gate_test.dart test/chain/presentation/review/review_pipeline_test.dart test/chain/presentation/review/finding_fixer_test.dart"
forbid: ['\bprint\(', '\[\s*''(chain-gate|bench|quick)'',']
commit: "refactor(agentctl): the chain gate, review and fixer ask for gates with GateCall"
---
# 09-04 · The chain gate, review and fixer build GateCalls

Part of [[specs/agentctl_commands/plan|plan]] · [[specs/agentctl_commands/notes/gate_call|GateCall]].

## Goal

The chain gate, the bench, the review pipeline and the finding fixer build their gate argv from `GateCall`; what reaches the sandbox is unchanged (A8).

## Do

- `tool/agentctl/pubspec.yaml` keeps its version.
- `chain_gate.dart`: the chain gate's list becomes `GateCall.chainGate(topic, tag, base: base).toArgs()`, the bench's `GateCall.bench(topic).toArgs()`, the fixer climb's `GateCall.quick(topic, since: head).toArgs()`.
- `review_pipeline.dart`: its `greenOrFix` argv is `GateCall.chainGate(topic, tag, base: …).toArgs()` with the same base.
- `finding_fixer.dart`: `final check = GateCall.quick(topic, since: head, requireNewTest: needsTest ? dir : null).toArgs();` (so `selfCheck = check.join(' ')` is unchanged) and `gate: GateCall.quick(topic, since: head, requireNewTest: needsTest ? dir : null, allowRemoved: allowFile).toArgs()`.
- Import `gates/domain/entities/gate_call.dart` in each; the existing `calls` assertions pass unedited.

## Don't

- Don't change when `--no-cache` is added (`GateRunner._cacheFlag`) or the allow-removed file.
