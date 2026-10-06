---
id: 01-20
title: "agentctl codegen in the gate sandbox"
packages: [tool/agentctl]
tdd: strict
runner: human
decisions: [D11]
read: ["tool/agentctl/lib/src/commands/agent_tools.dart", "tool/agentctl/lib/src/orchestrator/gate_runner.dart"]
files:
  - tool/agentctl/lib/src/orchestrator/agentctl_codegen.dart
  - tool/agentctl/lib/src/orchestrator/run_chain.dart
stubs: |
  // tool/agentctl/lib/src/orchestrator/agentctl_codegen.dart
  bool wantsCodegen(Workspace ws, List<String> pending, {required bool selfHosting});
  Future<ProcResult> agentctlCodegen(Workspace ws, StatePaths paths, Map<String, String> env);
tests:
  - file: tool/agentctl/test/agentctl_codegen_test.dart
    cases:
      - "an agent phase whose pending changes touch tool/agentctl runs build_runner there before the commit when the pubspec lists it (A16)"
      - "the generated files are staged in that phase commit (A16)"
      - "no codegen runs when the pubspec has no build_runner (A16)"
      - "no codegen runs when this phase changed nothing in tool/agentctl (A16)"
      - "codegen runs through the snapshot run.sh with AGENT_SELF_HOSTING=1 and cwd tool/agentctl (A17)"
      - "a failing codegen is logged and the phase continues to its gate"
verify: ["cd tool/agentctl && dart analyze --fatal-infos && dart test test/agentctl_codegen_test.dart"]
forbid: []
commit: "feat(agentctl): sandboxed codegen for self-hosted agentctl phases"
---
# 01-20 · agentctl codegen in the gate sandbox

Part of [[specs/edit_agentctl/plan|plan]] · [[specs/edit_agentctl/notes/self_hosting|self hosting]].

## Goal

Generated agentctl files in a [[specs/edit_agentctl/notes/self_hosting|self hosting]] commit are the orchestrator's, produced inside the sandbox.

## Do

- New `agentctl_codegen.dart`: `bool wantsCodegen(Workspace ws, List<String> pending)` (flag on, pubspec has `build_runner:`, a pending path under `tool/agentctl/`) and `Future<ProcResult> agentctlCodegen(Workspace ws, StatePaths paths, Map<String, String> env)` = `bash <runSh> dart run build_runner build -d` with `cwd: tool/agentctl` and `AGENT_SELF_HOSTING=1`.
- `run_chain.dart`: after each agent launch, before `commitPhase`, `wantsCodegen(ws, repo.pending())` → run it; a non-zero exit is logged, not halted (D11).

## Don't

- Don't run codegen on the host, in `verify:` or in a gate.
- Don't run it without the flag: Flutter packages keep `agentctl gen` in the agent sandbox.
