---
tags:
  - spec-note
topic: agentctl_commands
kind: decision
id: D13
---
# D13 · Registrations

`lib/agentctl.dart` registers `ConfigRepositoryInterface`, `TrustedRoot`, `RepoFor`, `BoardFor` and `AgentRunnerFor` in the run scope after its setup (07-02); `BoardFor` and `AgentRunnerFor` are new typedefs in `github/domain` and `agents/domain`. *(planner)*
