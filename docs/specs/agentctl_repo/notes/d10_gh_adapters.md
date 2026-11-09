---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D10
---
# D10 · gh adapters

`GhCli` splits into `GitHubIssues` and `GitHubRepository` (each under 400 lines), `GhBoard` becomes `BoardRepository`; `RedactingGitHub` decorates the new interface; `GhCli`/`GhBoard` survive as constructor shims until 07-08. The adapters take a `Workspace` (not a shell and a path), so the container can build `GitHubRepository`; `BoardRepository` is built by the entry points, since each command loads its own board config. *(planner, plan-critic)*
