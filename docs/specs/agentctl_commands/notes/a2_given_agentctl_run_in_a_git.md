---
tags:
  - spec-note
topic: agentctl_commands
kind: behaviour
id: A2
---
# A2 · Given agentctl run in a git

Given agentctl run in a git checkout, when it gets no arguments, then it prints the
usage on stdout and exits 2; when it gets `--help`, then the usage names every one of the
31 commands and it exits 0.
