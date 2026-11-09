---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A9
---
# A9 · Given a container with an AgentctlCommand

Given a container with an `AgentctlCommand` registered, when the runner gets its
name, then that command runs and its exit code is returned; nothing but the new file and
the generated container config changed.
