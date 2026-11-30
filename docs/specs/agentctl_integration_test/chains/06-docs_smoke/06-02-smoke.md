---
id: 06-02
title: A real device run through the gate sandbox
packages: [.]
tdd: none
runner: human
decisions: [D4]
read: []
verify:
  - just agentctl-test
commit: "docs(agentctl_integration_test): device run smoke"
---
# 06-02 · Smoke

Part of [[specs/agentctl_integration_test/plan|plan]] · a [[specs/agentctl_integration_test/notes/human_chain|human chain]] step ·
[[specs/agentctl_integration_test/notes/probe_findings|probe findings]].

## Goal

Prove [[specs/agentctl_integration_test/notes/a20_smoke|A20]] on this machine with the merged code.

## Do

- Recreate the 01-01 scratch app in `apps/probe_app` (untracked, not a workspace member) (two cases, one failing on an `expect`, each with `timeout: const Timeout(Duration(minutes: 5))`), seed its native assets.
- Compile the worktree's agentctl (`dart compile exe tool/agentctl/bin/agentctl.dart -o .agent/probe/agentctl`) and run
  `AGENT_SDK=<flutter root> bash tool/agentctl/sandbox/run.sh .agent/probe/agentctl t apps/probe_app/integration_test/smoke_test.dart`.
- Expect both cases by name with the right results (the failing one listed under its `integration_test/` path) and a
  non-zero exit. Xvfb lives in the sandbox's PID namespace, so it can't outlive the run; its stop is pinned by 03-03.
- Record the run (command, result, build time) as a row in [[specs/agentctl_integration_test/notes/probe_findings|probe findings]]; delete `apps/probe_app/` and `.agent/probe/`.

## Don't

- Don't commit the scratch app or the binary.
