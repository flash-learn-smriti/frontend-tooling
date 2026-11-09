---
tags:
  - spec-note
topic: agentctl_repo
kind: behaviour
id: A8
---
# A8 · Given a lib/ file outside lib/src/core/di/

Given a `lib/` file outside `lib/src/core/di/` and `lib/src/*/data/` that calls `Repo(`, `Git(`, `GhCli(`, `GhBoard(`, `ClaudeCli(`, `IoShell(`, `GitRepository(`, `GitHubRepository(`, `BoardRepository(` or `RunShLauncher(`, when the structure test runs, then it reports `<path>:<line>: constructs <Type>`; generated files, the entry points `lib/agentctl.dart` and `lib/src/orchestrator/entry.dart` (D16), a class's own constructor declaration and test files are exempt.
