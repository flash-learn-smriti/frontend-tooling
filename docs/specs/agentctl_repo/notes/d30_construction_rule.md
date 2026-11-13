---
tags:
  - spec-note
topic: agentctl_repo
kind: decision
id: D30
---
# D30 · Construction rule

`constructionIssues` reports `Repo(`, `Git(`, `GhCli(`, `GhBoard(`, `ClaudeCli(`, `IoShell(`, `GitRepository(`, `GitHubRepository(`, `BoardRepository(`, `RunShLauncher(` outside `core/di/`, `*/data/`, the two entry points, generated files and a class's own declaration (A8). *(planner)*
