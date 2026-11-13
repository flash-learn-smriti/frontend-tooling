---
id: 06-04
title: "probe-context gets its runner"
packages: [tool/agentctl]
tdd: refactor
decisions: [D11, D16]
read: []
files:
  - tool/agentctl/lib/src/commands/probe_context.dart
  - tool/agentctl/lib/agentctl.dart
verify:
  - "cd tool/agentctl && dart analyze --fatal-infos && dart test test/probe_context_test.dart"
forbid: ['\bprint\(']
commit: "refactor(agentctl): probe-context gets its runner"
---
# 06-04 · probe-context gets its runner

Part of [[specs/agentctl_repo/plan|plan]] · [[specs/agentctl_repo/notes/agent_runner|AgentRunner]] · [[specs/agentctl_repo/notes/claude_cli|ClaudeCli]] · [[specs/agentctl_repo/notes/refactor_verify|refactor verify]].

## Goal

`probe-context` builds no `ClaudeCli`; the entry point gives it an `AgentRunner`.

## Do

- The probe computes `sdk`, its temp `StatePaths` and the base env itself, so it takes a factory: `AgentRunner Function({required String worktree, required Map<String, String> baseEnv, required String Function(String session) transcriptPath, void Function(String line)? log}) runnerFor`, and calls it where it built `ClaudeCli`.
- `lib/agentctl.dart` passes a closure that builds `ClaudeCli` from those arguments, as the probe did (an entry point may construct, D16).
- Tests pass a closure returning a `FakeRunner` or a scripted runner (setup only).

## Don't

- Don't change the probe's output.
