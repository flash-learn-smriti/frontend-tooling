---
tags: [run-failure]
topic: agentctl_legacy
chain: "02"
finished: 2026-11-05
kind: gate
where: "02-06"
gate: "green"
failures: 1
cause: "verify failed: cd tool/agentctl && dart analyze --fatal-infos && dart test test/structure_test.dart test/agents/data/claude_cli_test.dart test/chain/presentation/agents/budget_guard_test.dart test/agentctl_dispatch_test.dart test/agentctl_gate_output_test.dart"
---
# green failed at 02-06 in chain 02

[[specs/agentctl_legacy/runs/chain-02|Chain 02 run]]
